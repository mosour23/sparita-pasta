-- Sparita customers, real orders, reservations, loyalty and menu photos.
-- Run after 20261007000000_admin_foundation.sql.
--
-- Customers sign in anonymously, so every phone has its own private account.
-- Customers never write to tables directly. They call the functions below,
-- which check every value and work out prices, discounts and points on the
-- server, so a modified app cannot change what an order costs.

-- ---------------------------------------------------------------------------
-- Private helpers (not reachable through the app's API)
-- ---------------------------------------------------------------------------

create schema if not exists private;
revoke all on schema private from public;

-- Returns a Saudi mobile number as +9665XXXXXXXX, or null when it is not one.
-- Accepts 05XXXXXXXX, 5XXXXXXXX, +9665XXXXXXXX, 009665XXXXXXXX and Arabic digits.
create or replace function private.normalize_saudi_mobile(p_phone text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case
    when cleaned ~ '^(?:\+966|00966|966|0)?5[0-9]{8}$'
      then '+966' || right(cleaned, 9)
    else null
  end
  from (
    select regexp_replace(
      translate(coalesce(p_phone, ''), '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹', '01234567890123456789'),
      '[\s()-]', '', 'g'
    ) as cleaned
  ) as input;
$$;

create or replace function private.touch_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- Customer profiles
-- ---------------------------------------------------------------------------

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '' check (char_length(full_name) <= 100),
  phone text not null default ''
    check (phone = '' or phone ~ '^\+9665[0-9]{8}$'),
  loyalty_points integer not null default 0 check (loyalty_points >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

drop trigger if exists profiles_touch_updated_at on public.profiles;
create trigger profiles_touch_updated_at
  before update on public.profiles
  for each row execute function private.touch_updated_at();

-- Every new sign-in (anonymous or permanent) gets an empty profile.
create or replace function private.create_profile_for_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id) values (new.id)
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created_create_profile on auth.users;
create trigger on_auth_user_created_create_profile
  after insert on auth.users
  for each row execute function private.create_profile_for_new_user();

-- Profiles for accounts that existed before this migration.
insert into public.profiles (id)
select id from auth.users
on conflict (id) do nothing;

-- ---------------------------------------------------------------------------
-- Loyalty history (points are only changed by the functions below)
-- ---------------------------------------------------------------------------

create table if not exists public.loyalty_transactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  order_id uuid references public.orders(id) on delete set null,
  points integer not null check (points <> 0),
  reason text not null check (reason in ('earned', 'redeemed', 'refunded', 'adjustment')),
  created_at timestamptz not null default now()
);

-- One "earned", one "redeemed" and one "refunded" entry per order at most.
create unique index if not exists loyalty_transactions_order_reason_idx
  on public.loyalty_transactions(order_id, reason)
  where order_id is not null;
create index if not exists loyalty_transactions_user_idx
  on public.loyalty_transactions(user_id, created_at desc);

-- ---------------------------------------------------------------------------
-- Promo codes (managed by admins; the app's DEMO10 code stays demo-only)
-- ---------------------------------------------------------------------------

create table if not exists public.promo_codes (
  code text primary key check (code = upper(code) and char_length(code) between 3 and 30),
  discount_sar numeric(10,2) not null check (discount_sar > 0),
  min_subtotal_sar numeric(10,2) not null default 0 check (min_subtotal_sar >= 0),
  is_active boolean not null default true,
  starts_at timestamptz,
  ends_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_at is null or starts_at is null or ends_at > starts_at)
);

drop trigger if exists promo_codes_touch_updated_at on public.promo_codes;
create trigger promo_codes_touch_updated_at
  before update on public.promo_codes
  for each row execute function private.touch_updated_at();

-- ---------------------------------------------------------------------------
-- Extra order details sent by the checkout screen
-- ---------------------------------------------------------------------------

alter table public.orders
  add column if not exists delivery_details jsonb not null default '{}'::jsonb,
  add column if not exists promo_code text,
  add column if not exists promo_discount_sar numeric(10,2) not null default 0
    check (promo_discount_sar >= 0),
  add column if not exists reward_code text
    check (reward_code in ('free_delivery', 'free_meal', 'points_100')),
  add column if not exists reward_discount_sar numeric(10,2) not null default 0
    check (reward_discount_sar >= 0),
  add column if not exists points_redeemed integer not null default 0
    check (points_redeemed >= 0),
  add column if not exists points_earned integer not null default 0
    check (points_earned >= 0);

create index if not exists orders_customer_created_idx
  on public.orders(customer_id, created_at desc);

-- ---------------------------------------------------------------------------
-- Reservations
-- ---------------------------------------------------------------------------

create table if not exists public.reservations (
  id uuid primary key default gen_random_uuid(),
  reservation_number text not null unique
    default ('RS-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8))),
  customer_id uuid references auth.users(id) on delete set null,
  branch_id text references public.branches(id) on delete set null,
  customer_name text not null check (char_length(customer_name) between 2 and 100),
  customer_phone text not null check (customer_phone ~ '^\+9665[0-9]{8}$'),
  reservation_date date not null,
  reservation_time time not null,
  guests integer not null check (guests between 1 and 12),
  is_family_section boolean not null default false,
  notes text not null default '' check (char_length(notes) <= 300),
  status text not null default 'pending'
    check (status in ('pending', 'confirmed', 'cancelled', 'completed', 'no_show')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

drop trigger if exists reservations_touch_updated_at on public.reservations;
create trigger reservations_touch_updated_at
  before update on public.reservations
  for each row execute function private.touch_updated_at();

create index if not exists reservations_branch_date_idx
  on public.reservations(branch_id, reservation_date, reservation_time);
create index if not exists reservations_customer_date_idx
  on public.reservations(customer_id, reservation_date desc);

-- ---------------------------------------------------------------------------
-- place_order: the only way to create an order
-- ---------------------------------------------------------------------------
--
-- p_items is a JSON list such as:
--   [{"menu_item_id": "item_2", "quantity": 2,
--     "option_choice_ids": ["<uuid>", ...], "instructions": "No onions"}]
-- Prices come from the database, never from the app.

create or replace function public.place_order(
  p_branch_id text,
  p_fulfillment_type text,
  p_customer_name text,
  p_customer_phone text,
  p_items jsonb,
  p_payment_method text default 'Cash',
  p_delivery_address text default null,
  p_delivery_details jsonb default '{}'::jsonb,
  p_order_notes text default '',
  p_promo_code text default null,
  p_reward_code text default null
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
  v_address text := nullif(btrim(coalesce(p_delivery_address, '')), '');
  v_notes text := btrim(coalesce(p_order_notes, ''));
  v_promo text := nullif(upper(btrim(coalesce(p_promo_code, ''))), '');
  v_order_id uuid;
  v_order_number text;
  v_line jsonb;
  v_item public.menu_items%rowtype;
  v_quantity integer;
  v_choice_ids uuid[];
  v_valid_choices integer;
  v_options jsonb;
  v_options_price numeric(10,2);
  v_instructions text;
  v_bad_group text;
  v_subtotal numeric(10,2) := 0;
  v_points integer;
  v_reward_cost integer := 0;
  v_reward_discount numeric(10,2) := 0;
  v_promo_row public.promo_codes%rowtype;
  v_promo_discount numeric(10,2) := 0;
  v_total numeric(10,2);
begin
  if v_uid is null then
    raise exception 'Sign-in required';
  end if;

  if not exists (
    select 1 from public.branches b where b.id = p_branch_id and b.is_active
  ) then
    raise exception 'Branch not available';
  end if;

  if p_fulfillment_type not in ('Delivery', 'Personal Pickup', 'Car Pickup') then
    raise exception 'Invalid fulfillment type';
  end if;
  if p_fulfillment_type = 'Delivery' and v_address is null then
    raise exception 'Delivery address required';
  end if;

  if char_length(v_name) not between 2 and 100 then
    raise exception 'Customer name required';
  end if;
  if v_phone is null then
    raise exception 'Valid Saudi mobile number required';
  end if;
  if char_length(v_notes) > 500 then
    raise exception 'Order notes are too long';
  end if;

  -- Online card payments need a payment provider, which is not connected yet.
  if coalesce(p_payment_method, '') not in ('Cash', 'Card at handoff') then
    raise exception 'Payment method not available';
  end if;

  if jsonb_typeof(p_items) is distinct from 'array'
     or jsonb_array_length(p_items) not between 1 and 50 then
    raise exception 'Order must have between 1 and 50 lines';
  end if;

  if (
    select count(*) from public.orders o
    where o.customer_id = v_uid and o.created_at > now() - interval '10 minutes'
  ) >= 5 then
    raise exception 'Too many orders. Please wait a few minutes.';
  end if;

  -- Lock this customer's points while the order is created.
  insert into public.profiles (id) values (v_uid) on conflict (id) do nothing;
  select p.loyalty_points into v_points
  from public.profiles p where p.id = v_uid
  for update;

  insert into public.orders (
    customer_id, branch_id, fulfillment_type, customer_name, customer_phone,
    delivery_address, delivery_details, order_notes, payment_method,
    subtotal_sar, total_sar
  ) values (
    v_uid, p_branch_id, p_fulfillment_type, v_name, v_phone,
    case when p_fulfillment_type = 'Delivery' then v_address end,
    case when jsonb_typeof(p_delivery_details) = 'object'
      then p_delivery_details else '{}'::jsonb end,
    v_notes, p_payment_method, 0, 0
  )
  returning id, order_number into v_order_id, v_order_number;

  for v_line in select value from jsonb_array_elements(p_items) loop
    select m.* into v_item
    from public.menu_items m
    where m.id = v_line->>'menu_item_id' and m.is_available;
    if not found then
      raise exception 'Menu item not available: %', coalesce(v_line->>'menu_item_id', '?');
    end if;

    v_quantity := (v_line->>'quantity')::integer;
    if v_quantity is null or v_quantity not between 1 and 50 then
      raise exception 'Quantity must be between 1 and 50';
    end if;

    v_instructions := btrim(coalesce(v_line->>'instructions', ''));
    if char_length(v_instructions) > 300 then
      raise exception 'Item instructions are too long';
    end if;

    select coalesce(array_agg(distinct value::uuid), '{}')
    into v_choice_ids
    from jsonb_array_elements_text(
      case when jsonb_typeof(v_line->'option_choice_ids') = 'array'
        then v_line->'option_choice_ids' else '[]'::jsonb end
    );

    -- Every chosen option must belong to this dish and be available.
    select
      count(*),
      coalesce(sum(c.price_delta_sar), 0),
      coalesce(jsonb_agg(jsonb_build_object(
        'choice_id', c.id,
        'group_en', g.name_en,
        'group_ar', g.name_ar,
        'label_en', c.label_en,
        'label_ar', c.label_ar,
        'price_delta_sar', c.price_delta_sar
      ) order by g.sort_order, c.sort_order), '[]'::jsonb)
    into v_valid_choices, v_options_price, v_options
    from public.option_choices c
    join public.option_groups g on g.id = c.group_id
    where c.id = any(v_choice_ids)
      and g.item_id = v_item.id
      and g.is_active
      and c.is_available;

    if v_valid_choices <> cardinality(v_choice_ids) then
      raise exception 'Option not available for %', v_item.name_en;
    end if;

    -- Each option group must have an allowed number of choices.
    select g.name_en into v_bad_group
    from public.option_groups g
    left join public.option_choices c
      on c.group_id = g.id and c.id = any(v_choice_ids)
    where g.item_id = v_item.id and g.is_active
    group by g.id, g.name_en, g.min_selections, g.max_selections, g.is_required
    having count(c.id) < greatest(g.min_selections, case when g.is_required then 1 else 0 end)
        or count(c.id) > g.max_selections
    limit 1;

    if v_bad_group is not null then
      raise exception 'Check the "%" choices for %', v_bad_group, v_item.name_en;
    end if;

    insert into public.order_items (
      order_id, menu_item_id, item_name_snapshot, quantity,
      unit_price_sar, selected_options, instructions
    ) values (
      v_order_id, v_item.id, v_item.name_en, v_quantity,
      v_item.price_sar + v_options_price, v_options, v_instructions
    );

    v_subtotal := v_subtotal + (v_item.price_sar + v_options_price) * v_quantity;
  end loop;

  -- Loyalty rewards, matching the app's LoyaltyProvider.
  if p_reward_code is not null then
    case p_reward_code
      when 'free_delivery' then v_reward_cost := 150; v_reward_discount := 5.00;
      when 'free_meal' then v_reward_cost := 500; v_reward_discount := 24.90;
      when 'points_100' then v_reward_cost := 100; v_reward_discount := 10.00;
      else raise exception 'Invalid reward';
    end case;
    if v_points < v_reward_cost then
      raise exception 'Not enough loyalty points';
    end if;
    v_reward_discount := least(v_reward_discount, v_subtotal);

    update public.profiles
    set loyalty_points = loyalty_points - v_reward_cost
    where id = v_uid;
    insert into public.loyalty_transactions (user_id, order_id, points, reason)
    values (v_uid, v_order_id, -v_reward_cost, 'redeemed');
  end if;

  if v_promo is not null then
    select pc.* into v_promo_row
    from public.promo_codes pc
    where pc.code = v_promo
      and pc.is_active
      and (pc.starts_at is null or pc.starts_at <= now())
      and (pc.ends_at is null or pc.ends_at > now())
      and pc.min_subtotal_sar <= v_subtotal;
    if not found then
      raise exception 'Promo code not valid';
    end if;
    v_promo_discount := least(v_promo_row.discount_sar, v_subtotal - v_reward_discount);
  end if;

  v_total := v_subtotal - v_reward_discount - v_promo_discount;

  update public.orders
  set subtotal_sar = v_subtotal,
      reward_code = p_reward_code,
      reward_discount_sar = v_reward_discount,
      points_redeemed = v_reward_cost,
      promo_code = v_promo,
      promo_discount_sar = v_promo_discount,
      discount_sar = v_reward_discount + v_promo_discount,
      delivery_fee_sar = 0,
      total_sar = v_total
  where id = v_order_id;

  -- Save name and phone for next time if the profile has none yet.
  update public.profiles
  set full_name = case when full_name = '' then v_name else full_name end,
      phone = case when phone = '' then v_phone else phone end
  where id = v_uid;

  return jsonb_build_object(
    'id', v_order_id,
    'order_number', v_order_number,
    'status', 'pending',
    'subtotal_sar', v_subtotal,
    'reward_discount_sar', v_reward_discount,
    'promo_discount_sar', v_promo_discount,
    'discount_sar', v_reward_discount + v_promo_discount,
    'delivery_fee_sar', 0,
    'total_sar', v_total,
    'points_redeemed', v_reward_cost
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- set_order_status: now also handles loyalty points
-- ---------------------------------------------------------------------------
-- Completed: the customer earns 1 point per 10 SAR of subtotal.
-- Cancelled: points spent on a reward are given back.
-- Completed and cancelled orders are closed and cannot change again.

create or replace function public.set_order_status(p_order_id uuid, p_new_status text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_order public.orders%rowtype;
  v_points integer;
  v_rows integer;
begin
  if p_new_status not in ('pending', 'confirmed', 'preparing', 'ready', 'completed', 'cancelled') then
    raise exception 'Invalid order status';
  end if;

  select o.* into v_order
  from public.orders o
  where o.id = p_order_id
  for update;

  if not found or not public.can_access_branch(v_order.branch_id) then
    raise exception 'Order not found or access denied';
  end if;

  if v_order.status = p_new_status then
    return;
  end if;
  if v_order.status in ('completed', 'cancelled') then
    raise exception 'This order is closed and cannot change status';
  end if;

  update public.orders
  set status = p_new_status, updated_at = now()
  where id = p_order_id;

  if v_order.customer_id is null then
    return;
  end if;

  if p_new_status = 'completed' then
    v_points := floor(v_order.subtotal_sar / 10)::integer;
    if v_points > 0 then
      insert into public.loyalty_transactions (user_id, order_id, points, reason)
      values (v_order.customer_id, v_order.id, v_points, 'earned')
      on conflict (order_id, reason) where order_id is not null do nothing;
      get diagnostics v_rows = row_count;
      if v_rows > 0 then
        update public.profiles
        set loyalty_points = loyalty_points + v_points
        where id = v_order.customer_id;
        update public.orders set points_earned = v_points where id = v_order.id;
      end if;
    end if;
  elsif p_new_status = 'cancelled' and v_order.points_redeemed > 0 then
    insert into public.loyalty_transactions (user_id, order_id, points, reason)
    values (v_order.customer_id, v_order.id, v_order.points_redeemed, 'refunded')
    on conflict (order_id, reason) where order_id is not null do nothing;
    get diagnostics v_rows = row_count;
    if v_rows > 0 then
      update public.profiles
      set loyalty_points = loyalty_points + v_order.points_redeemed
      where id = v_order.customer_id;
    end if;
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- Reservation functions
-- ---------------------------------------------------------------------------
-- Times are checked against Saudi time (Asia/Riyadh).

create or replace function public.create_reservation(
  p_branch_id text,
  p_customer_name text,
  p_customer_phone text,
  p_reservation_date date,
  p_reservation_time time,
  p_guests integer,
  p_is_family_section boolean default false,
  p_notes text default ''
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

  insert into public.reservations (
    customer_id, branch_id, customer_name, customer_phone,
    reservation_date, reservation_time, guests, is_family_section, notes
  ) values (
    v_uid, p_branch_id, v_name, v_phone,
    p_reservation_date, p_reservation_time, p_guests,
    coalesce(p_is_family_section, false), v_notes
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
    'status', 'pending'
  );
end;
$$;

-- Customers can cancel their own upcoming reservation.
create or replace function public.cancel_my_reservation(p_reservation_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.reservations r
  set status = 'cancelled'
  where r.id = p_reservation_id
    and r.customer_id = auth.uid()
    and r.status in ('pending', 'confirmed')
    and r.reservation_date + r.reservation_time > now() at time zone 'Asia/Riyadh';
  if not found then
    raise exception 'Reservation not found or can no longer be cancelled';
  end if;
end;
$$;

-- Staff change the status of reservations at their own branch.
create or replace function public.set_reservation_status(p_reservation_id uuid, p_new_status text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_branch_id text;
begin
  if p_new_status not in ('pending', 'confirmed', 'cancelled', 'completed', 'no_show') then
    raise exception 'Invalid reservation status';
  end if;

  select r.branch_id into v_branch_id
  from public.reservations r
  where r.id = p_reservation_id;

  if not found or not public.can_access_branch(v_branch_id) then
    raise exception 'Reservation not found or access denied';
  end if;

  update public.reservations
  set status = p_new_status
  where id = p_reservation_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- Row-level security
-- ---------------------------------------------------------------------------

alter table public.profiles enable row level security;
alter table public.loyalty_transactions enable row level security;
alter table public.promo_codes enable row level security;
alter table public.reservations enable row level security;

drop policy if exists "customers read own profile" on public.profiles;
create policy "customers read own profile" on public.profiles
  for select to authenticated
  using ((select auth.uid()) = id or (select public.is_admin()));
drop policy if exists "customers update own profile" on public.profiles;
create policy "customers update own profile" on public.profiles
  for update to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

drop policy if exists "customers read own loyalty history" on public.loyalty_transactions;
create policy "customers read own loyalty history" on public.loyalty_transactions
  for select to authenticated
  using ((select auth.uid()) = user_id or (select public.is_admin()));

drop policy if exists "admins manage promo codes" on public.promo_codes;
create policy "admins manage promo codes" on public.promo_codes
  for all to authenticated
  using ((select public.is_admin())) with check ((select public.is_admin()));

drop policy if exists "customers read own reservations" on public.reservations;
create policy "customers read own reservations" on public.reservations
  for select to authenticated
  using ((select auth.uid()) = customer_id);
drop policy if exists "staff reads assigned reservations" on public.reservations;
create policy "staff reads assigned reservations" on public.reservations
  for select to authenticated
  using (public.can_access_branch(branch_id));

drop policy if exists "customers read own orders" on public.orders;
create policy "customers read own orders" on public.orders
  for select to authenticated
  using ((select auth.uid()) = customer_id);
drop policy if exists "customers read own order items" on public.order_items;
create policy "customers read own order items" on public.order_items
  for select to authenticated
  using (
    exists (
      select 1 from public.orders o
      where o.id = order_id and o.customer_id = (select auth.uid())
    )
  );

-- ---------------------------------------------------------------------------
-- Table and function access
-- ---------------------------------------------------------------------------
-- Supabase may grant full table access to new tables by default. Start from
-- nothing and grant only what the app needs; policies above then pick rows.

revoke all on public.profiles, public.loyalty_transactions,
  public.promo_codes, public.reservations from anon, authenticated;
revoke insert, update, delete on public.orders, public.order_items
  from anon, authenticated;

grant select on public.profiles to authenticated;
grant update (full_name, phone) on public.profiles to authenticated;
grant select on public.loyalty_transactions to authenticated;
grant select, insert, update, delete on public.promo_codes to authenticated;
grant select on public.reservations to authenticated;

revoke all on function public.place_order(
  text, text, text, text, jsonb, text, text, jsonb, text, text, text
) from public, anon;
grant execute on function public.place_order(
  text, text, text, text, jsonb, text, text, jsonb, text, text, text
) to authenticated;

revoke all on function public.create_reservation(
  text, text, text, date, time, integer, boolean, text
) from public, anon;
grant execute on function public.create_reservation(
  text, text, text, date, time, integer, boolean, text
) to authenticated;

revoke all on function public.cancel_my_reservation(uuid) from public, anon;
grant execute on function public.cancel_my_reservation(uuid) to authenticated;

revoke all on function public.set_reservation_status(uuid, text) from public, anon;
grant execute on function public.set_reservation_status(uuid, text) to authenticated;

revoke all on function public.set_order_status(uuid, text) from public, anon;
grant execute on function public.set_order_status(uuid, text) to authenticated;

revoke all on all functions in schema private from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Menu photos
-- ---------------------------------------------------------------------------
-- Anyone can view photos through their public link. Only admins can upload,
-- replace or delete them. JPEG, PNG or WebP, up to 5 MB.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('menu-images', 'menu-images', true, 5242880,
  array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;

drop policy if exists "admins read menu images" on storage.objects;
create policy "admins read menu images" on storage.objects
  for select to authenticated
  using (bucket_id = 'menu-images' and (select public.is_admin()));
drop policy if exists "admins upload menu images" on storage.objects;
create policy "admins upload menu images" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'menu-images' and (select public.is_admin()));
drop policy if exists "admins replace menu images" on storage.objects;
create policy "admins replace menu images" on storage.objects
  for update to authenticated
  using (bucket_id = 'menu-images' and (select public.is_admin()))
  with check (bucket_id = 'menu-images' and (select public.is_admin()));
drop policy if exists "admins delete menu images" on storage.objects;
create policy "admins delete menu images" on storage.objects
  for delete to authenticated
  using (bucket_id = 'menu-images' and (select public.is_admin()));
