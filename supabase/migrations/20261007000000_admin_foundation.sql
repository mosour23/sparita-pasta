-- Sparita admin foundation. Run in the Supabase SQL editor or via migrations.
-- The mobile/web app only receives a publishable key; authorization is enforced here.

create table if not exists public.branches (
  id text primary key,
  name_en text not null,
  name_ar text not null default '',
  address_en text not null default '',
  address_ar text not null default '',
  phone text not null default '',
  whatsapp_number text not null default '',
  map_query text not null default '',
  opening_hours_en text not null default '',
  opening_hours_ar text not null default '',
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.categories (
  id text primary key,
  name_en text not null,
  name_ar text not null default '',
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.menu_items (
  id text primary key default gen_random_uuid()::text,
  category_id text references public.categories(id) on delete set null,
  name_en text not null,
  name_ar text not null default '',
  description_en text not null default '',
  description_ar text not null default '',
  price_sar numeric(10,2) not null check (price_sar >= 0),
  image_url text,
  is_featured boolean not null default false,
  is_available boolean not null default true,
  allergen_codes text[] not null default '{}',
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.option_groups (
  id uuid primary key default gen_random_uuid(),
  item_id text not null references public.menu_items(id) on delete cascade,
  name_en text not null,
  name_ar text not null default '',
  selection_type text not null default 'single' check (selection_type in ('single', 'multiple')),
  min_selections integer not null default 0 check (min_selections >= 0),
  max_selections integer not null default 1 check (max_selections > 0),
  is_required boolean not null default false,
  is_active boolean not null default true,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (min_selections <= max_selections)
);

create table if not exists public.option_choices (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.option_groups(id) on delete cascade,
  label_en text not null,
  label_ar text not null default '',
  price_delta_sar numeric(10,2) not null default 0,
  is_available boolean not null default true,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.user_roles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  role text not null check (role in ('admin', 'staff')),
  branch_id text references public.branches(id) on delete set null,
  created_at timestamptz not null default now()
);

create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  order_number text not null unique default ('SP-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8))),
  customer_id uuid references auth.users(id) on delete set null,
  branch_id text references public.branches(id) on delete set null,
  status text not null default 'pending'
    check (status in ('pending', 'confirmed', 'preparing', 'ready', 'completed', 'cancelled')),
  fulfillment_type text not null check (fulfillment_type in ('Delivery', 'Personal Pickup', 'Car Pickup')),
  customer_name text not null,
  customer_phone text not null,
  delivery_address text,
  order_notes text not null default '',
  subtotal_sar numeric(10,2) not null check (subtotal_sar >= 0),
  delivery_fee_sar numeric(10,2) not null default 0 check (delivery_fee_sar >= 0),
  discount_sar numeric(10,2) not null default 0 check (discount_sar >= 0),
  total_sar numeric(10,2) not null check (total_sar >= 0),
  payment_method text not null default 'Cash',
  payment_status text not null default 'unpaid' check (payment_status in ('unpaid', 'paid', 'refunded')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  menu_item_id text references public.menu_items(id) on delete set null,
  item_name_snapshot text not null,
  quantity integer not null check (quantity > 0),
  unit_price_sar numeric(10,2) not null check (unit_price_sar >= 0),
  selected_options jsonb not null default '[]'::jsonb,
  instructions text not null default '',
  created_at timestamptz not null default now()
);

create index if not exists menu_items_category_idx on public.menu_items(category_id, sort_order);
create index if not exists option_groups_item_idx on public.option_groups(item_id, sort_order);
create index if not exists option_choices_group_idx on public.option_choices(group_id, sort_order);
create index if not exists orders_created_idx on public.orders(created_at desc);
create index if not exists orders_branch_status_idx on public.orders(branch_id, status);
create index if not exists order_items_order_idx on public.order_items(order_id);

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.user_roles r
    where r.user_id = auth.uid() and r.role = 'admin'
  );
$$;

create or replace function public.is_staff()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.user_roles r
    where r.user_id = auth.uid() and r.role in ('admin', 'staff')
  );
$$;

create or replace function public.can_access_branch(p_branch_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.user_roles r
    where r.user_id = auth.uid()
      and r.role in ('admin', 'staff')
      and (r.role = 'admin' or (p_branch_id is not null and r.branch_id = p_branch_id))
  );
$$;

create or replace function public.set_order_status(p_order_id uuid, p_new_status text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_branch_id text;
begin
  if p_new_status not in ('pending', 'confirmed', 'preparing', 'ready', 'completed', 'cancelled') then
    raise exception 'Invalid order status';
  end if;

  select o.branch_id into v_branch_id
  from public.orders o
  where o.id = p_order_id;

  if not found or not public.can_access_branch(v_branch_id) then
    raise exception 'Order not found or access denied';
  end if;

  update public.orders
  set status = p_new_status, updated_at = now()
  where id = p_order_id;
end;
$$;

alter table public.branches enable row level security;
alter table public.categories enable row level security;
alter table public.menu_items enable row level security;
alter table public.option_groups enable row level security;
alter table public.option_choices enable row level security;
alter table public.user_roles enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;

drop policy if exists "public reads active branches" on public.branches;
create policy "public reads active branches" on public.branches
  for select to anon, authenticated using (is_active);
drop policy if exists "staff reads assigned branches" on public.branches;
create policy "staff reads assigned branches" on public.branches
  for select to authenticated using (public.can_access_branch(id));
drop policy if exists "admins manage branches" on public.branches;
create policy "admins manage branches" on public.branches
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

drop policy if exists "public reads active categories" on public.categories;
create policy "public reads active categories" on public.categories
  for select to anon, authenticated using (is_active);
drop policy if exists "staff reads all categories" on public.categories;
create policy "staff reads all categories" on public.categories
  for select to authenticated using (public.is_staff());
drop policy if exists "admins manage categories" on public.categories;
create policy "admins manage categories" on public.categories
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

drop policy if exists "public reads available menu" on public.menu_items;
create policy "public reads available menu" on public.menu_items
  for select to anon, authenticated using (is_available);
drop policy if exists "staff reads all menu" on public.menu_items;
create policy "staff reads all menu" on public.menu_items
  for select to authenticated using (public.is_staff());
drop policy if exists "admins manage menu" on public.menu_items;
create policy "admins manage menu" on public.menu_items
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

drop policy if exists "public reads active option groups" on public.option_groups;
create policy "public reads active option groups" on public.option_groups
  for select to anon, authenticated using (
    is_active and exists (
      select 1 from public.menu_items m
      where m.id = item_id and m.is_available
    )
  );
drop policy if exists "staff reads all option groups" on public.option_groups;
create policy "staff reads all option groups" on public.option_groups
  for select to authenticated using (public.is_staff());
drop policy if exists "admins manage option groups" on public.option_groups;
create policy "admins manage option groups" on public.option_groups
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

drop policy if exists "public reads available option choices" on public.option_choices;
create policy "public reads available option choices" on public.option_choices
  for select to anon, authenticated using (
    is_available and exists (
      select 1 from public.option_groups g
      join public.menu_items m on m.id = g.item_id
      where g.id = group_id and g.is_active and m.is_available
    )
  );
drop policy if exists "staff reads all option choices" on public.option_choices;
create policy "staff reads all option choices" on public.option_choices
  for select to authenticated using (public.is_staff());
drop policy if exists "admins manage option choices" on public.option_choices;
create policy "admins manage option choices" on public.option_choices
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

drop policy if exists "users read own role and admins read roles" on public.user_roles;
create policy "users read own role and admins read roles" on public.user_roles
  for select to authenticated using (user_id = auth.uid() or public.is_admin());

drop policy if exists "staff reads assigned orders" on public.orders;
create policy "staff reads assigned orders" on public.orders
  for select to authenticated using (public.can_access_branch(branch_id));
drop policy if exists "staff reads items for assigned orders" on public.order_items;
create policy "staff reads items for assigned orders" on public.order_items
  for select to authenticated using (
    exists (
      select 1 from public.orders o
      where o.id = order_id and public.can_access_branch(o.branch_id)
    )
  );

grant usage on schema public to anon, authenticated;
grant select on public.branches, public.categories, public.menu_items,
  public.option_groups, public.option_choices to anon, authenticated;
grant select on public.user_roles, public.orders, public.order_items to authenticated;
grant insert, update, delete on public.branches, public.categories,
  public.menu_items, public.option_groups, public.option_choices to authenticated;
grant execute on function public.is_admin() to anon, authenticated;
grant execute on function public.is_staff() to anon, authenticated;
grant execute on function public.can_access_branch(text) to anon, authenticated;
grant execute on function public.set_order_status(uuid, text) to authenticated;
revoke all on function public.set_order_status(uuid, text) from public, anon;

insert into public.categories (id, name_en, name_ar, sort_order) values
  ('cat_pasta', 'Pasta', 'الباستا', 1),
  ('cat_pizza', 'Pizza', 'البيتزا', 2),
  ('cat_sandwiches', 'Sandwiches', 'السندويتشات', 3),
  ('cat_appetizers', 'Appetizers', 'المقبلات', 4),
  ('cat_drinks', 'Drinks', 'المشروبات', 5)
on conflict (id) do nothing;

-- Demo catalog copied from the bundled app menu. Confirm every field with the
-- restaurant before using these records for real ordering.
insert into public.menu_items (
  id, category_id, name_en, description_en, price_sar, image_url, is_featured, sort_order
) values
  ('salad_caesar', 'cat_appetizers', 'Caesar Salad', 'Fresh romaine, parmesan, croutons, and Caesar dressing', 15.00, 'assets/caesar_salad.jpg', true, 1),
  ('item_2', 'cat_pizza', 'Margherita', 'Tomato sauce, mozzarella, and fresh basil', 24.00, 'assets/margherita.jpg', false, 2),
  ('item_3', 'cat_sandwiches', 'Shanghai Chicken', 'Crispy chicken with sweet and spicy Shanghai sauce', 27.00, 'assets/shanghai_chicken.jpg', true, 3),
  ('item_4', 'cat_pasta', 'Pesto Pasta', 'Pasta tossed in aromatic basil pesto', 25.00, 'assets/pesto_pasta.jpg', false, 4),
  ('item_5', 'cat_pizza', 'Pepperoni Pizza', 'Tomato sauce, mozzarella, and spicy pepperoni', 30.00, 'assets/pepperoni_pizza.jpg', true, 5),
  ('pizza_veggie', 'cat_pizza', 'Veggie Pizza', 'Fresh vegetables, tomato sauce, and mozzarella', 27.00, 'assets/veggie_pizza.jpg', false, 6),
  ('pizza_four_cheese', 'cat_pizza', '4 Cheese Pizza', 'Four-cheese blend with tomato sauce', 30.00, 'assets/four_cheese_pizza.jpg', true, 7),
  ('pizza_mushroom', 'cat_pizza', 'Mushroom Pizza', 'Mushrooms, tomato sauce, and mozzarella', 30.00, 'assets/mushroom_pizza.jpg', false, 8),
  ('pizza_cream_mushroom', 'cat_pizza', 'Cream Mushroom Pizza', 'Creamy mushroom sauce, mozzarella, and herbs', 33.00, 'assets/cream_mushroom_pizza.jpg', false, 9),
  ('pizza_chicken_dynamite', 'cat_pizza', 'Chicken Dynamite Pizza', 'Neapolitan pizza topped with chicken dynamite', 30.00, 'assets/chicken_dynamite_pizza.jpg', false, 10),
  ('pizza_chicken_pesto', 'cat_pizza', 'Chicken Pesto Pizza', 'Neapolitan pizza topped with chicken pesto', 33.00, 'assets/chicken_pesto_pizza.jpg', false, 11),
  ('pasta_mixed', 'cat_pasta', 'Mixed Pasta', 'A creamy mix of pasta, seasoned chicken, shrimp, and vegetables', 25.00, 'assets/mixed_pasta.jpg', true, 12),
  ('pasta_signature', 'cat_pasta', 'Sparita Signature Pasta', 'Sparita house pasta with signature sauce', 25.00, 'assets/sparita_signature_pasta.jpg', false, 13),
  ('pasta_red_sauce', 'cat_pasta', 'Red Sauce Pasta', 'Pasta with rich tomato red sauce', 24.00, 'assets/red_sauce_pasta.jpg', false, 14),
  ('pasta_cheetos', 'cat_pasta', 'Cheetos Pasta', 'Creamy pasta topped with crunchy spicy cheese Cheetos', 25.00, 'assets/cheetos_pasta.jpg', true, 15),
  ('pasta_three_cheese', 'cat_pasta', 'Three Cheese Pasta', 'Creamy pasta made with three rich cheeses', 29.00, 'assets/three_cheese_pasta.jpg', false, 16),
  ('pasta_foil_baked', 'cat_pasta', 'Foil-Baked Pasta', 'Oven-baked pasta sealed for rich flavor', 32.00, 'assets/foil_baked_pasta.jpg', false, 17),
  ('pasta_smoked_foil_baked', 'cat_pasta', 'Smoked Foil-Baked Pasta', 'Smoked oven-baked pasta with a savory finish', 34.00, 'assets/smoked_foil_baked_pasta.jpg', false, 18),
  ('sandwich_shrimp_fajita', 'cat_sandwiches', 'Shrimp Fajita', 'Seasoned shrimp with fresh fajita vegetables', 18.00, 'assets/shrimp_fajita.jpg', false, 19),
  ('sandwich_dynamite_shrimp', 'cat_sandwiches', 'Dynamite Shrimp', 'Crispy shrimp with a bold creamy sauce', 18.00, 'assets/dynamite_shrimp.jpg', false, 20),
  ('sandwich_shanghai_shrimp', 'cat_sandwiches', 'Shanghai Shrimp', 'Seasoned shrimp with Shanghai-style flavors', 18.00, 'assets/shanghai_shrimp.jpg', false, 21),
  ('sandwich_bbq_shrimp', 'cat_sandwiches', 'BBQ Shrimp', 'Shrimp glazed with Sparita BBQ sauce', 25.00, 'assets/bbq_shrimp.jpg', false, 22),
  ('sandwich_chicken_fajita', 'cat_sandwiches', 'Chicken Fajita', 'Seasoned chicken with fresh fajita vegetables', 14.00, 'assets/chicken_fajita.jpg', false, 23),
  ('sandwich_bbq_chicken', 'cat_sandwiches', 'BBQ Chicken', 'Tender chicken with Sparita BBQ sauce', 14.00, 'assets/bbq_chicken.jpg', false, 24),
  ('salad_chicken_pasta', 'cat_appetizers', 'Chicken Pasta Salad', 'Chicken and pasta with fresh salad ingredients', 21.00, 'assets/chicken_pasta_salad.jpg', false, 25),
  ('side_chicken_puree', 'cat_appetizers', 'Chicken Puree', 'Smooth chicken puree prepared Sparita-style', 22.00, 'assets/chicken_puree.jpg', false, 26),
  ('side_grape_leaves_fatteh', 'cat_appetizers', 'Grape Leaves Fatteh', 'Grape leaves with creamy fatteh toppings', 15.00, 'assets/grape_leaves_fatteh.jpg', false, 27),
  ('side_mac_and_cheese', 'cat_appetizers', 'Mac & Cheese', 'Creamy macaroni baked with rich cheese', 24.00, 'assets/mac_and_cheese.jpg', false, 28),
  ('side_shrimp_basket', 'cat_appetizers', 'Shrimp Basket', 'Crispy shrimp served in a generous basket', 21.00, 'assets/shrimp_basket.jpg', false, 29),
  ('side_potato_wedges', 'cat_appetizers', 'Potato Wedges', 'Golden seasoned potato wedges', 7.00, 'assets/potato_wedges.jpg', false, 30),
  ('drink_water', 'cat_drinks', 'Water', 'Refreshing bottled water', 1.00, 'assets/water.jpg', true, 31),
  ('drink_pepsi', 'cat_drinks', 'Pepsi', 'Chilled Pepsi', 3.00, 'assets/pepsi.svg', true, 32),
  ('drink_7up', 'cat_drinks', '7up', 'Chilled 7up', 3.00, 'assets/7up.svg', false, 33),
  ('drink_mirinda', 'cat_drinks', 'Mirinda', 'Chilled Mirinda', 3.00, 'assets/mirinda.jpg', false, 34),
  ('drink_mountain_dew', 'cat_drinks', 'Mountain Dew', 'Chilled Mountain Dew', 3.00, 'assets/mountain_dew.svg', false, 35),
  ('drink_lipton', 'cat_drinks', 'Lipton', 'Chilled Lipton iced tea', 3.00, 'assets/lipton.svg', false, 36)
on conflict (id) do nothing;

insert into public.branches (
  id, name_en, name_ar, address_en, address_ar, phone, whatsapp_number,
  map_query, opening_hours_en, opening_hours_ar
) values
  (
    'al_nuqra', 'Al-Nuqra Branch', 'فرع النقرة',
    'Fahd Al Ali Al Arifi, Al-Nuqra, Hail', 'فهد العلي العريفي، النقرة، حائل',
    '054 771 6126', '966547716126',
    'Fahd Al Ali Al Arifi, Al-Nuqra, Hail, Saudi Arabia',
    'Daily, 2:00 PM - 3:00 AM', 'يوميًا، ٢:٠٠ مساءً - ٣:٠٠ صباحًا'
  ),
  (
    'al_suwaifla', 'Al-Suwaifla Branch', 'فرع السويفلة',
    'HP8H+3R3, Al-Suwaifla, Hail', 'HP8H+3R3، السويفلة، حائل',
    '050 913 1971', '966509131971',
    'HP8H+3R3, Al-Suwaifla, Hail, Saudi Arabia',
    'Daily, 2:00 PM - 3:00 AM', 'يوميًا، ٢:٠٠ مساءً - ٣:٠٠ صباحًا'
  )
on conflict (id) do nothing;
