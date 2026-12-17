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
-- 3. Rewards from the owner's list: a free Pepsi for 300 points and a free
--    salad for 500 points (Free Delivery for 150 stays).
-- 4. Meal card: every completed order earns one stamp. With 6 stamps the
--    customer gets the most expensive dish of their next order free.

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
-- 3 and 4. Rewards and meal stamps
-- ---------------------------------------------------------------------------

alter table public.profiles
  add column if not exists meal_stamps integer not null default 0
    check (meal_stamps >= 0);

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

-- place_order: same as before, plus the new rewards and the meal card.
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
  v_stamps integer;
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
  select p.loyalty_points, p.meal_stamps into v_points, v_stamps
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

  -- Meal card: after 6 completed orders, the most expensive dish in this
  -- order is free. It uses 6 stamps and no points.
  if p_reward_code = 'stamp_free_meal' then
    if v_stamps < 6 then
      raise exception 'Not enough meal stamps';
    end if;
    select coalesce(max(oi.unit_price_sar), 0) into v_reward_discount
    from public.order_items oi
    where oi.order_id = v_order_id;
    v_reward_discount := least(v_reward_discount, v_subtotal);

    update public.profiles
    set meal_stamps = meal_stamps - 6
    where id = v_uid;

  -- Points rewards, matching the app's LoyaltyProvider.
  elsif p_reward_code is not null then
    case p_reward_code
      when 'free_delivery' then v_reward_cost := 150; v_reward_discount := 5.00;
      when 'free_pepsi' then v_reward_cost := 300; v_reward_discount := 3.00;
      when 'free_salad' then v_reward_cost := 500; v_reward_discount := 15.00;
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
    'points_redeemed', v_reward_cost,
    'stamps_redeemed', case when p_reward_code = 'stamp_free_meal' then 6 else 0 end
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
    -- One meal stamp per completed order. The free meal itself earns none.
    if v_order.reward_code is distinct from 'stamp_free_meal' then
      update public.profiles
      set meal_stamps = meal_stamps + 1
      where id = v_order.customer_id;
    end if;
  elsif p_new_status = 'cancelled' and v_order.reward_code = 'stamp_free_meal' then
    -- Give the 6 stamps back. A cancelled order is closed, so this runs once.
    update public.profiles
    set meal_stamps = meal_stamps + 6
    where id = v_order.customer_id;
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
