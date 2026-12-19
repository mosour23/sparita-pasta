-- Sparita: a table map for bookings, and links to delivery apps.
--
-- Run after 20261217000000_owner_deals_boxes_rewards.sql. Safe to run
-- more than once.
--
-- 1. Tables: the admin sets each branch's tables in Admin -> Tables (number,
--    seats, place on the map, family section). Customers booking a table can
--    pick a free one on the map, or leave the choice to the restaurant. A
--    booked table is taken for 2 hours either side of the booking time.
--    Nothing is added here: the map appears once the admin adds tables.
-- 2. Delivery apps: the admin adds the restaurant's pages on delivery apps
--    in Admin -> Contact & VAT. Home shows a button for each app that is on.

-- ---------------------------------------------------------------------------
-- 1. Tables
-- ---------------------------------------------------------------------------

create table if not exists public.restaurant_tables (
  id uuid primary key default gen_random_uuid(),
  branch_id text not null references public.branches(id) on delete cascade,
  table_number integer not null check (table_number between 1 and 999),
  seats integer not null check (seats between 1 and 12),
  -- Place on the map: 12 rows by 6 columns, counted from 0.
  grid_row integer not null check (grid_row between 0 and 11),
  grid_col integer not null check (grid_col between 0 and 5),
  is_family boolean not null default false,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint restaurant_tables_number_unique unique (branch_id, table_number),
  constraint restaurant_tables_place_unique unique (branch_id, grid_row, grid_col)
);

drop trigger if exists restaurant_tables_touch_updated_at
  on public.restaurant_tables;
create trigger restaurant_tables_touch_updated_at
  before update on public.restaurant_tables
  for each row execute function private.touch_updated_at();

alter table public.restaurant_tables enable row level security;

drop policy if exists "everyone reads active tables" on public.restaurant_tables;
create policy "everyone reads active tables" on public.restaurant_tables
  for select to anon, authenticated
  using (
    is_active and exists (
      select 1 from public.branches b where b.id = branch_id and b.is_active
    )
  );

drop policy if exists "staff reads branch tables" on public.restaurant_tables;
create policy "staff reads branch tables" on public.restaurant_tables
  for select to authenticated
  using (public.can_access_branch(branch_id));

drop policy if exists "admins manage tables" on public.restaurant_tables;
create policy "admins manage tables" on public.restaurant_tables
  for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

revoke all on public.restaurant_tables from anon, authenticated;
grant select on public.restaurant_tables to anon, authenticated;
grant insert, update, delete on public.restaurant_tables to authenticated;

-- The table a booking is for. Empty when the restaurant chooses.
alter table public.reservations
  add column if not exists table_id uuid
    references public.restaurant_tables(id) on delete set null;

create index if not exists reservations_table_date_idx
  on public.reservations(table_id, reservation_date);

-- Tables booked within 2 hours of a time. Returns table ids only, so
-- customers see which tables are taken without seeing anyone's booking.
create or replace function public.booked_table_ids(
  p_branch_id text,
  p_date date,
  p_time time
)
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select distinct r.table_id
  from public.reservations r
  where r.branch_id = p_branch_id
    and r.table_id is not null
    and r.status in ('pending', 'confirmed')
    and r.reservation_date between p_date - 1 and p_date + 1
    and r.reservation_date + r.reservation_time > (p_date + p_time) - interval '2 hours'
    and r.reservation_date + r.reservation_time < (p_date + p_time) + interval '2 hours';
$$;

-- create_reservation gains p_table_id. The old version (without it) is
-- removed so there is only one.
drop function if exists public.create_reservation(
  text, text, text, date, time, integer, boolean, text
);

create or replace function public.create_reservation(
  p_branch_id text,
  p_customer_name text,
  p_customer_phone text,
  p_reservation_date date,
  p_reservation_time time,
  p_guests integer,
  p_is_family_section boolean default false,
  p_notes text default '',
  p_table_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_name text := btrim(coalesce(p_customer_name, ''));
  v_phone text := private.normalize_saudi_mobile(p_customer_phone);
  v_notes text := btrim(coalesce(p_notes, ''));
  v_now_riyadh timestamp := now() at time zone 'Asia/Riyadh';
  v_table public.restaurant_tables%rowtype;
  v_id uuid;
  v_number text;
begin
  if v_uid is null then
    raise exception 'Sign-in required';
  end if;
  if not exists (
    select 1 from public.branches b where b.id = p_branch_id and b.is_active
  ) then
    raise exception 'Branch not available';
  end if;
  if char_length(v_name) not between 2 and 100 then
    raise exception 'Customer name required';
  end if;
  if v_phone is null then
    raise exception 'Valid Saudi mobile number required';
  end if;
  if p_guests is null or p_guests not between 1 and 12 then
    raise exception 'Guests must be between 1 and 12';
  end if;
  if p_reservation_date is null or p_reservation_time is null
     or p_reservation_date + p_reservation_time <= v_now_riyadh then
    raise exception 'Reservation time has already passed';
  end if;
  if p_reservation_date > v_now_riyadh::date + 365 then
    raise exception 'Reservations can be made up to one year ahead';
  end if;
  if char_length(v_notes) > 300 then
    raise exception 'Notes are too long';
  end if;

  if (
    select count(*) from public.reservations r
    where r.customer_id = v_uid
      and r.status in ('pending', 'confirmed')
      and r.reservation_date >= v_now_riyadh::date
  ) >= 3 then
    raise exception 'You already have 3 upcoming reservations';
  end if;

  if p_table_id is not null then
    select t.* into v_table
    from public.restaurant_tables t
    where t.id = p_table_id;
    if not found or not v_table.is_active or v_table.branch_id <> p_branch_id then
      raise exception 'Table not available';
    end if;
    if p_guests > v_table.seats then
      raise exception 'Table too small';
    end if;
    -- Two customers booking the same table at once: the second one waits
    -- here, then sees the first booking.
    perform pg_advisory_xact_lock(hashtextextended(p_table_id::text, 0));
    if exists (
      select 1
      from public.booked_table_ids(
        p_branch_id, p_reservation_date, p_reservation_time
      ) as booked(table_id)
      where booked.table_id = p_table_id
    ) then
      raise exception 'Table already booked';
    end if;
  end if;

  insert into public.reservations (
    customer_id, branch_id, customer_name, customer_phone,
    reservation_date, reservation_time, guests, is_family_section, notes,
    table_id
  ) values (
    v_uid, p_branch_id, v_name, v_phone,
    p_reservation_date, p_reservation_time, p_guests,
    coalesce(p_is_family_section, false), v_notes,
    p_table_id
  )
  returning id, reservation_number into v_id, v_number;

  insert into public.profiles (id) values (v_uid) on conflict (id) do nothing;
  update public.profiles
  set full_name = case when full_name = '' then v_name else full_name end,
      phone = case when phone = '' then v_phone else phone end
  where id = v_uid;

  return jsonb_build_object(
    'id', v_id,
    'reservation_number', v_number,
    'status', 'pending',
    'table_number', v_table.table_number
  );
end;
$$;

revoke all on function public.create_reservation(
  text, text, text, date, time, integer, boolean, text, uuid
) from public, anon;
grant execute on function public.create_reservation(
  text, text, text, date, time, integer, boolean, text, uuid
) to authenticated;

revoke all on function public.booked_table_ids(text, date, time) from public;
grant execute on function public.booked_table_ids(text, date, time)
  to anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2. Delivery app links
-- ---------------------------------------------------------------------------
-- A list such as:
--   [{"name": "HungerStation", "url": "https://...", "enabled": true}]
-- Up to 8 apps. Each needs a name (1 to 40 letters) and a full https:// link.

alter table public.restaurant_settings
  add column if not exists delivery_apps jsonb not null default '[]'::jsonb;

create or replace function private.check_delivery_apps()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if jsonb_typeof(new.delivery_apps) <> 'array'
     or jsonb_array_length(new.delivery_apps) > 8 then
    raise exception 'Delivery apps must be a list of up to 8 apps';
  end if;
  if exists (
    select 1
    from jsonb_array_elements(new.delivery_apps) as app(value)
    where jsonb_typeof(app.value) <> 'object'
      or char_length(btrim(coalesce(app.value ->> 'name', ''))) not between 1 and 40
      or coalesce(app.value ->> 'url', '') !~ '^https://[^[:space:]/]+'
      or jsonb_typeof(coalesce(app.value -> 'enabled', 'true'::jsonb)) <> 'boolean'
  ) then
    raise exception 'Each delivery app needs a name and a link that starts with https://';
  end if;
  return new;
end;
$$;

drop trigger if exists restaurant_settings_check_delivery_apps
  on public.restaurant_settings;
create trigger restaurant_settings_check_delivery_apps
  before insert or update of delivery_apps on public.restaurant_settings
  for each row execute function private.check_delivery_apps();

grant update (delivery_apps) on public.restaurant_settings to authenticated;

revoke all on function private.check_delivery_apps() from public, anon, authenticated;
