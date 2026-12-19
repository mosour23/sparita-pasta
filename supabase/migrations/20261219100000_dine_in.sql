-- Sparita: dine-in orders. Customers sitting in the restaurant order from
-- the app to their table and pay at the table.
--
-- Run after 20261219000000_dish_ratings.sql (it needs the tables from
-- 20261217100000_tables_and_delivery_apps.sql). Safe to run more than once.
--
-- 1. Branches get a dine-in switch (on by default). Admin -> Tables turns it
--    off or on for each branch. Customers only see Dine-in at a branch that
--    has the switch on and at least one table switched on.
-- 2. Orders can be 'Dine-in' and keep the table (table_id) and its number
--    (table_number). The number stays on the order if the table is deleted.
-- 3. place_order accepts 'Dine-in' with the table's id in
--    p_delivery_details ->> 'table_id'. It checks the table belongs to the
--    branch and is switched on, and charges no delivery fee. Everything else
--    works as before (offers, meal card, VAT).

-- ---------------------------------------------------------------------------
-- 1. Dine-in switch for each branch
-- ---------------------------------------------------------------------------

alter table public.branches
  add column if not exists dine_in_enabled boolean not null default true;

-- ---------------------------------------------------------------------------
-- 2. Dine-in orders and their table
-- ---------------------------------------------------------------------------

do $$
declare
  v_name text;
begin
  for v_name in
    select c.conname
    from pg_constraint c
    where c.conrelid = 'public.orders'::regclass
      and c.contype = 'c'
      and pg_get_constraintdef(c.oid) like '%fulfillment_type%'
  loop
    execute format('alter table public.orders drop constraint %I', v_name);
  end loop;
end;
$$;

alter table public.orders
  add constraint orders_fulfillment_type_check
    check (fulfillment_type in (
      'Delivery', 'Personal Pickup', 'Car Pickup', 'Dine-in'
    ));

alter table public.orders
  add column if not exists table_id uuid
    references public.restaurant_tables(id) on delete set null;
alter table public.orders
  add column if not exists table_number integer;

create index if not exists orders_table_id_idx on public.orders (table_id);

-- ---------------------------------------------------------------------------
-- 3. place_order with dine-in
-- ---------------------------------------------------------------------------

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
  v_settings public.restaurant_settings%rowtype;
  v_stamps integer;
  v_stamps_used integer := 0;
  v_reward_discount numeric(10,2) := 0;
  v_offer jsonb;
  v_offer_min numeric(10,2);
  v_free_item public.menu_items%rowtype;
  v_free_items jsonb := '[]'::jsonb;
  v_delivery_fee numeric(10,2) := 0;
  v_promo_row public.promo_codes%rowtype;
  v_promo_discount numeric(10,2) := 0;
  v_total numeric(10,2);
  v_details jsonb := case when jsonb_typeof(p_delivery_details) = 'object'
    then p_delivery_details else '{}'::jsonb end;
  v_table_text text;
  v_table public.restaurant_tables%rowtype;
begin
  if v_uid is null then
    raise exception 'Sign-in required';
  end if;

  if not exists (
    select 1 from public.branches b where b.id = p_branch_id and b.is_active
  ) then
    raise exception 'Branch not available';
  end if;

  if p_fulfillment_type not in ('Delivery', 'Personal Pickup', 'Car Pickup', 'Dine-in') then
    raise exception 'Invalid fulfillment type';
  end if;

  -- Dine-in: the branch must take dine-in orders and the table must be one
  -- of its tables that is switched on. The table number saved on the
  -- order comes from the table itself, not from the phone.
  if p_fulfillment_type = 'Dine-in' then
    if not exists (
      select 1 from public.branches b
      where b.id = p_branch_id and b.dine_in_enabled
    ) then
      raise exception 'Dine-in not available';
    end if;
    v_table_text := btrim(coalesce(v_details->>'table_id', ''));
    if v_table_text !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
      raise exception 'Table not available';
    end if;
    select t.* into v_table
    from public.restaurant_tables t
    where t.id = v_table_text::uuid
      and t.branch_id = p_branch_id
      and t.is_active;
    if not found then
      raise exception 'Table not available';
    end if;
    v_details := (v_details - 'address' - 'area' - 'car_type' - 'car_color'
      - 'license_plate' - 'pickup_location')
      || jsonb_build_object(
        'method', 'Dine-in',
        'table_id', v_table.id,
        'table_number', v_table.table_number::text
      );
  else
    v_details := v_details - 'table_id' - 'table_number';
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

  if p_reward_code is not null and p_reward_code <> 'stamp_free_meal' then
    raise exception 'Invalid reward';
  end if;

  select s.* into v_settings from public.restaurant_settings s where s.id;
  if not found then
    raise exception 'Restaurant settings missing';
  end if;

  -- Lock this customer's meal stamps while the order is created.
  insert into public.profiles (id) values (v_uid) on conflict (id) do nothing;
  select p.meal_stamps into v_stamps
  from public.profiles p where p.id = v_uid
  for update;

  insert into public.orders (
    customer_id, branch_id, fulfillment_type, customer_name, customer_phone,
    delivery_address, delivery_details, order_notes, payment_method,
    subtotal_sar, total_sar, table_id, table_number
  ) values (
    v_uid, p_branch_id, p_fulfillment_type, v_name, v_phone,
    case when p_fulfillment_type = 'Delivery' then v_address end,
    v_details,
    v_notes, p_payment_method, 0, 0,
    case when p_fulfillment_type = 'Dine-in' then v_table.id end,
    case when p_fulfillment_type = 'Dine-in' then v_table.table_number end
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

  -- Meal card: with enough stamps, the most expensive dish in this order
  -- is free.
  if p_reward_code = 'stamp_free_meal' then
    if not v_settings.meal_card_enabled then
      raise exception 'Invalid reward';
    end if;
    if v_stamps < v_settings.meal_card_meals then
      raise exception 'Not enough meal stamps';
    end if;
    select coalesce(max(oi.unit_price_sar), 0) into v_reward_discount
    from public.order_items oi
    where oi.order_id = v_order_id;
    v_reward_discount := least(v_reward_discount, v_subtotal);
    v_stamps_used := v_settings.meal_card_meals;

    update public.profiles
    set meal_stamps = meal_stamps - v_stamps_used
    where id = v_uid;
  end if;

  -- Free items the admin offers from an order total. Every offer the order
  -- reaches is added as a free line, so the kitchen sees it.
  for v_offer in
    select value from jsonb_array_elements(v_settings.free_item_offers)
  loop
    v_offer_min := (v_offer->>'min_order_sar')::numeric;
    continue when v_offer_min is null or v_subtotal < v_offer_min;
    select m.* into v_free_item
    from public.menu_items m
    where m.id = v_offer->>'menu_item_id' and m.is_available;
    continue when not found;
    insert into public.order_items (
      order_id, menu_item_id, item_name_snapshot, quantity,
      unit_price_sar, selected_options, instructions
    ) values (
      v_order_id, v_free_item.id, v_free_item.name_en || ' (free offer)', 1,
      0, '[]'::jsonb, ''
    );
    v_free_items := v_free_items || jsonb_build_object(
      'menu_item_id', v_free_item.id,
      'name_en', v_free_item.name_en,
      'name_ar', v_free_item.name_ar
    );
  end loop;

  -- Delivery fee, unless the order reaches the free delivery total.
  if p_fulfillment_type = 'Delivery' then
    v_delivery_fee := case
      when v_settings.free_delivery_min_sar is not null
        and v_subtotal >= v_settings.free_delivery_min_sar then 0
      else v_settings.delivery_fee_sar
    end;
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

  v_total := v_subtotal - v_reward_discount - v_promo_discount + v_delivery_fee;

  update public.orders
  set subtotal_sar = v_subtotal,
      reward_code = p_reward_code,
      reward_discount_sar = v_reward_discount,
      points_redeemed = 0,
      stamps_redeemed = v_stamps_used,
      promo_code = v_promo,
      promo_discount_sar = v_promo_discount,
      discount_sar = v_reward_discount + v_promo_discount,
      delivery_fee_sar = v_delivery_fee,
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
    'delivery_fee_sar', v_delivery_fee,
    'total_sar', v_total,
    'points_redeemed', 0,
    'stamps_redeemed', v_stamps_used,
    'free_items', v_free_items,
    'table_number', case when p_fulfillment_type = 'Dine-in'
      then v_table.table_number end
  );
end;
$$;

revoke all on function public.place_order(
  text, text, text, text, jsonb, text, text, jsonb, text, text, text
) from public, anon;
grant execute on function public.place_order(
  text, text, text, text, jsonb, text, text, jsonb, text, text, text
) to authenticated;

-- Check: should show one row per branch with dine_in_enabled = true, and
-- 'Dine-in' in the order type rule.
--   select id, dine_in_enabled from public.branches order by id;
--   select pg_get_constraintdef(oid) from pg_constraint
--   where conname = 'orders_fulfillment_type_check';
