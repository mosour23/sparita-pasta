-- Sparita: live order status and ordering hours.
--
-- Run after 20261219000000_dish_ratings.sql. Safe to run more than once.
--
-- 1. Live order status. Orders get one more step, "Out for delivery" (for
--    delivery orders only), and every order keeps the time of each step in
--    status_history, so customers can follow their order in the app:
--    received -> confirmed -> preparing -> ready (or out for delivery) ->
--    completed.
--
-- 2. Ordering hours. The owner sets, for each branch, the hours it takes
--    orders on each day of the week (Saudi time), and can pause orders at
--    any time. The database refuses an order when the branch is closed, so
--    the rule holds even if a phone has an old copy of the app.
--
--    A branch with no hours set keeps taking orders at any time, as before.

-- ---------------------------------------------------------------------------
-- 1. Order status

-- Allow the new status. The old rule's name is looked up, because it was
-- created without one.
do $$
declare
  v_name text;
begin
  for v_name in
    select c.conname
    from pg_constraint c
    where c.conrelid = 'public.orders'::regclass
      and c.contype = 'c'
      and pg_get_constraintdef(c.oid) like '%status%'
      and pg_get_constraintdef(c.oid) not like '%payment_status%'
      and pg_get_constraintdef(c.oid) not like '%fulfillment_type%'
  loop
    execute format('alter table public.orders drop constraint %I', v_name);
  end loop;
end;
$$;

alter table public.orders
  add constraint orders_status_check check (status in (
    'pending', 'confirmed', 'preparing', 'ready', 'out_for_delivery',
    'completed', 'cancelled'
  ));

alter table public.orders
  add column if not exists status_history jsonb not null default '[]'::jsonb;

-- Older orders: the time they were placed and, when their status has moved
-- on since, the time of their last change.
update public.orders o
set status_history = case
  when o.status = 'pending' then
    jsonb_build_array(jsonb_build_object('status', 'pending', 'at', o.created_at))
  else jsonb_build_array(
    jsonb_build_object('status', 'pending', 'at', o.created_at),
    jsonb_build_object('status', o.status, 'at', o.updated_at)
  )
end
where o.status_history = '[]'::jsonb;

create or replace function private.track_order_status()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    new.status_history := jsonb_build_array(
      jsonb_build_object('status', new.status, 'at', now())
    );
  elsif new.status is distinct from old.status then
    new.status_history := coalesce(old.status_history, '[]'::jsonb)
      || jsonb_build_array(jsonb_build_object('status', new.status, 'at', now()));
  end if;
  return new;
end;
$$;

drop trigger if exists orders_track_status on public.orders;
create trigger orders_track_status
  before insert or update of status on public.orders
  for each row execute function private.track_order_status();

-- Same as before, plus "out_for_delivery" for delivery orders.
create or replace function public.set_order_status(p_order_id uuid, p_new_status text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_order public.orders%rowtype;
  v_rows integer;
begin
  if p_new_status not in (
    'pending', 'confirmed', 'preparing', 'ready', 'out_for_delivery',
    'completed', 'cancelled'
  ) then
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
  if p_new_status = 'out_for_delivery' and v_order.fulfillment_type <> 'Delivery' then
    raise exception 'Out for delivery is only for delivery orders';
  end if;

  update public.orders
  set status = p_new_status, updated_at = now()
  where id = p_order_id;

  if v_order.customer_id is null then
    return;
  end if;

  -- One meal stamp per completed order while the meal card is on. The free
  -- meal itself earns none.
  if p_new_status = 'completed' then
    if v_order.stamps_redeemed = 0 and coalesce((
      select s.meal_card_enabled from public.restaurant_settings s where s.id
    ), false) then
      update public.profiles
      set meal_stamps = meal_stamps + 1
      where id = v_order.customer_id;
    end if;
  elsif p_new_status = 'cancelled' and v_order.stamps_redeemed > 0 then
    -- Give the stamps back. A cancelled order is closed, so this runs once.
    update public.profiles
    set meal_stamps = meal_stamps + v_order.stamps_redeemed
    where id = v_order.customer_id;
  -- Orders placed before points were removed may still have spent points.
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

revoke all on function public.set_order_status(uuid, text) from public, anon;
grant execute on function public.set_order_status(uuid, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 2. Ordering hours

-- weekly_hours looks like
--   {"mon": {"open": "14:00", "close": "03:00"}, "fri": null, ...}
-- with 24 hour Saudi times. A missing or null day is closed all day. A
-- closing time earlier than the opening time runs past midnight into the
-- next day. The same opening and closing time means open all day.
-- When weekly_hours itself is null, the branch takes orders at any time.
alter table public.branches
  add column if not exists weekly_hours jsonb,
  add column if not exists orders_paused boolean not null default false;

create or replace function private.valid_weekly_hours(p_hours jsonb)
returns boolean
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_key text;
  v_day jsonb;
begin
  if p_hours is null then
    return true;
  end if;
  if jsonb_typeof(p_hours) <> 'object' then
    return false;
  end if;
  for v_key, v_day in select key, value from jsonb_each(p_hours) loop
    if v_key not in ('mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun') then
      return false;
    end if;
    continue when jsonb_typeof(v_day) = 'null';
    if jsonb_typeof(v_day) <> 'object'
      or coalesce(v_day->>'open', '') !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'
      or coalesce(v_day->>'close', '') !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'
    then
      return false;
    end if;
  end loop;
  return true;
end;
$$;

alter table public.branches drop constraint if exists branches_weekly_hours_check;
alter table public.branches
  add constraint branches_weekly_hours_check
  check (private.valid_weekly_hours(weekly_hours));

-- Whether a day's hours cover a time of that day, and whether they run
-- past midnight into the next day.
create or replace function private.day_hours_cover(p_day jsonb, p_time time)
returns boolean
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_open time;
  v_close time;
begin
  if p_day is null or jsonb_typeof(p_day) <> 'object' then
    return false;
  end if;
  v_open := (p_day->>'open')::time;
  v_close := (p_day->>'close')::time;
  if v_open = v_close then
    return true;
  end if;
  if v_open < v_close then
    return p_time >= v_open and p_time < v_close;
  end if;
  -- Runs past midnight: today's part starts at the opening time.
  return p_time >= v_open;
end;
$$;

create or replace function public.branch_is_open(
  p_branch_id text,
  p_at timestamptz default now()
)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_branch record;
  v_local timestamp;
  v_days constant text[] := array['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
  v_today text;
  v_yesterday text;
  v_previous jsonb;
begin
  select b.weekly_hours, b.orders_paused into v_branch
  from public.branches b
  where b.id = p_branch_id;
  if not found then
    return true;
  end if;
  if v_branch.orders_paused then
    return false;
  end if;
  if v_branch.weekly_hours is null then
    return true;
  end if;

  v_local := p_at at time zone 'Asia/Riyadh';
  v_today := v_days[extract(isodow from v_local)::integer];
  v_yesterday := v_days[extract(isodow from v_local - interval '1 day')::integer];

  if private.day_hours_cover(v_branch.weekly_hours->v_today, v_local::time) then
    return true;
  end if;

  -- Yesterday's hours that run past midnight.
  v_previous := v_branch.weekly_hours->v_yesterday;
  if v_previous is not null and jsonb_typeof(v_previous) = 'object'
    and (v_previous->>'close')::time < (v_previous->>'open')::time
    and v_local::time < (v_previous->>'close')::time
  then
    return true;
  end if;
  return false;
end;
$$;

revoke all on function public.branch_is_open(text, timestamptz) from public;
grant execute on function public.branch_is_open(text, timestamptz) to anon, authenticated;

create or replace function private.reject_orders_when_closed()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.branch_id is not null and not public.branch_is_open(new.branch_id) then
    raise exception 'Branch closed: this branch is not taking orders right now';
  end if;
  return new;
end;
$$;

drop trigger if exists orders_reject_when_closed on public.orders;
create trigger orders_reject_when_closed
  before insert on public.orders
  for each row execute function private.reject_orders_when_closed();
