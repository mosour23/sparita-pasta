-- Sparita: features from the owner's September 2026 meeting notes.
--
-- Run after 20261215000000_vat_and_restaurant_settings.sql. Safe to run
-- more than once.
--
-- 1. Flash deals: a dish can have a "price before the deal". When it is
--    higher than the price, the app shows the dish under Flash Deals on Home
--    with the old price crossed out. Admins set it in Admin -> Menu.
-- 2. Boxes: a new "Boxes" menu section with a Mystery Box and a Family Box.
--    Check both prices with the owner; they can be changed in Admin -> Menu.
-- 3. Offers instead of points (the owner's wish): the admin decides, in
--    Admin -> Offers, the delivery fee, the order total for free delivery and
--    free items given from an order total (starting with a Pepsi from SAR 300
--    and a Caesar salad from SAR 500). Points are no longer earned or spent;
--    the old columns stay so past orders keep their history.
-- 4. Meal card: every completed order earns one stamp. With enough stamps
--    (6 unless the admin changes it) the most expensive dish of the next
--    order is free. The admin can switch the meal card off.

-- ---------------------------------------------------------------------------
-- 1. Price before the deal
-- ---------------------------------------------------------------------------

alter table public.menu_items
  add column if not exists original_price_sar numeric(10,2)
    check (original_price_sar is null or original_price_sar >= 0);

-- ---------------------------------------------------------------------------
-- 2. Boxes
-- ---------------------------------------------------------------------------

insert into public.categories (id, name_en, name_ar, sort_order) values
  ('cat_boxes', 'Boxes', 'البوكسات', 50)
on conflict (id) do nothing;

insert into public.menu_items (
  id, category_id, name_en, name_ar, description_en, description_ar,
  price_sar, original_price_sar, image_url, is_featured, sort_order
) values
  (
    'box_mystery', 'cat_boxes', 'Mystery Box', 'بوكس المفاجأة',
    'A surprise selection from the chef. You find out what is inside when it arrives.',
    'تشكيلة مفاجئة يختارها الشيف، تكتشف محتواها عند الاستلام.',
    50.00, 70.00, null, false, 0
  ),
  (
    'box_family', 'cat_boxes', 'Family Box', 'بوكس العائلة',
    'A sharing box for the whole family, picked by the chef.',
    'بوكس للمشاركة مع العائلة كلها، يختاره الشيف.',
    120.00, null, null, false, 1
  )
on conflict (id) do nothing;

-- ---------------------------------------------------------------------------
-- 3. Offers, set by the admin
-- ---------------------------------------------------------------------------

alter table public.restaurant_settings
  add column if not exists delivery_fee_sar numeric(10,2) not null default 0
    check (delivery_fee_sar >= 0),
  -- Null means no free delivery offer.
  add column if not exists free_delivery_min_sar numeric(10,2) default 200
    check (free_delivery_min_sar is null or free_delivery_min_sar >= 0),
  -- A list of {"menu_item_id": "...", "min_order_sar": 300}.
  add column if not exists free_item_offers jsonb not null
    default '[{"menu_item_id": "drink_pepsi", "min_order_sar": 300},
              {"menu_item_id": "salad_caesar", "min_order_sar": 500}]'::jsonb
    check (jsonb_typeof(free_item_offers) = 'array'
           and jsonb_array_length(free_item_offers) <= 10),
  add column if not exists meal_card_enabled boolean not null default true,
  add column if not exists meal_card_meals integer not null default 6
    check (meal_card_meals between 2 and 20);

grant update (
  delivery_fee_sar, free_delivery_min_sar, free_item_offers,
  meal_card_enabled, meal_card_meals
) on public.restaurant_settings to authenticated;

-- ---------------------------------------------------------------------------
-- 4. Meal card stamps
-- ---------------------------------------------------------------------------

alter table public.profiles
  add column if not exists meal_stamps integer not null default 0
    check (meal_stamps >= 0);

alter table public.orders
  add column if not exists stamps_redeemed integer not null default 0
    check (stamps_redeemed >= 0);

-- Allow the new reward codes on orders.
do $$
declare
  v_name text;
begin
  for v_name in
    select c.conname
    from pg_constraint c
    where c.conrelid = 'public.orders'::regclass
      and c.contype = 'c'
      and pg_get_constraintdef(c.oid) like '%reward_code%'
  loop
    execute format('alter table public.orders drop constraint %I', v_name);
  end loop;
end;
$$;

alter table public.orders
  add constraint orders_reward_code_check
    check (reward_code in (
      'free_delivery', 'free_meal', 'points_100',
      'free_pepsi', 'free_salad', 'stamp_free_meal'
    ));

-- place_order: same as before, but with the admin's offers instead of
-- points: delivery fee, free delivery, free items and the meal card.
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
    'free_items', v_free_items
  );
end;
$$;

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

  -- Points are no longer earned (the owner swapped them for offers).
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
  -- Orders placed before this change may still have spent points.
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

revoke all on function public.place_order(
  text, text, text, text, jsonb, text, text, jsonb, text, text, text
) from public, anon;
grant execute on function public.place_order(
  text, text, text, text, jsonb, text, text, jsonb, text, text, text
) to authenticated;

revoke all on function public.set_order_status(uuid, text) from public, anon;
grant execute on function public.set_order_status(uuid, text) to authenticated;
