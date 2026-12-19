-- Sparita: dish ratings.
--
-- Run after 20261217100000_tables_and_delivery_apps.sql. Safe to run more
-- than once.
--
-- Customers rate a dish from 1 to 5 stars, with an optional comment, once
-- staff have marked an order with that dish as Completed. Each customer has
-- one rating per dish and can change it later.
--
-- The menu shows each dish's average stars and how many ratings it has.
-- Comments are never shown to other customers: only admins read them, in
-- Admin -> Ratings, where they can hide a rating. A hidden rating no longer
-- counts toward the dish's average.

-- ---------------------------------------------------------------------------
-- Ratings
-- ---------------------------------------------------------------------------

create table if not exists public.dish_ratings (
  id uuid primary key default gen_random_uuid(),
  menu_item_id text not null references public.menu_items(id) on delete cascade,
  customer_id uuid not null references auth.users(id) on delete cascade,
  -- The completed order that allowed the rating (the newest one).
  order_id uuid references public.orders(id) on delete set null,
  stars smallint not null check (stars between 1 and 5),
  comment text not null default '' check (char_length(comment) <= 300),
  is_hidden boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint dish_ratings_one_per_customer unique (customer_id, menu_item_id)
);

create index if not exists dish_ratings_item_idx
  on public.dish_ratings(menu_item_id) where not is_hidden;
create index if not exists dish_ratings_created_idx
  on public.dish_ratings(created_at desc);

drop trigger if exists dish_ratings_touch_updated_at on public.dish_ratings;
create trigger dish_ratings_touch_updated_at
  before update on public.dish_ratings
  for each row execute function private.touch_updated_at();

-- The average and count shown on the menu, kept up to date by the trigger
-- below so the menu loads them with the dish.
alter table public.menu_items
  add column if not exists rating_average numeric(2,1)
    check (rating_average is null or rating_average between 1 and 5),
  add column if not exists rating_count integer not null default 0
    check (rating_count >= 0);

create or replace function private.refresh_dish_rating(p_menu_item_id text)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.menu_items m
  set rating_average = summary.average,
      rating_count = summary.total
  from (
    select round(avg(r.stars)::numeric, 1) as average, count(*)::integer as total
    from public.dish_ratings r
    where r.menu_item_id = p_menu_item_id and not r.is_hidden
  ) as summary
  where m.id = p_menu_item_id;
$$;

create or replace function private.dish_ratings_changed()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op in ('UPDATE', 'DELETE') then
    perform private.refresh_dish_rating(old.menu_item_id);
  end if;
  if tg_op in ('INSERT', 'UPDATE')
     and (tg_op = 'INSERT' or new.menu_item_id is distinct from old.menu_item_id
          or new.stars is distinct from old.stars
          or new.is_hidden is distinct from old.is_hidden) then
    perform private.refresh_dish_rating(new.menu_item_id);
  end if;
  return null;
end;
$$;

drop trigger if exists dish_ratings_refresh_menu on public.dish_ratings;
create trigger dish_ratings_refresh_menu
  after insert or update or delete on public.dish_ratings
  for each row execute function private.dish_ratings_changed();

-- ---------------------------------------------------------------------------
-- rate_dish: the only way to add or change a rating
-- ---------------------------------------------------------------------------

create or replace function public.rate_dish(
  p_menu_item_id text,
  p_stars integer,
  p_comment text default ''
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_customer uuid := auth.uid();
  v_comment text := btrim(coalesce(p_comment, ''));
  v_order uuid;
  v_rating public.dish_ratings%rowtype;
begin
  if v_customer is null then
    raise exception 'Sign-in required';
  end if;
  if p_stars is null or p_stars not between 1 and 5 then
    raise exception 'Choose from 1 to 5 stars';
  end if;
  if char_length(v_comment) > 300 then
    raise exception 'Comment is too long';
  end if;

  select o.id into v_order
  from public.orders o
  join public.order_items oi on oi.order_id = o.id
  where o.customer_id = v_customer
    and o.status = 'completed'
    and oi.menu_item_id = p_menu_item_id
  order by o.created_at desc
  limit 1;

  if v_order is null then
    raise exception 'Only dishes from completed orders can be rated';
  end if;

  -- A rating the admin hid stays hidden when the customer changes it.
  insert into public.dish_ratings (menu_item_id, customer_id, order_id, stars, comment)
  values (p_menu_item_id, v_customer, v_order, p_stars, v_comment)
  on conflict (customer_id, menu_item_id) do update
    set stars = excluded.stars,
        comment = excluded.comment,
        order_id = excluded.order_id
  returning * into v_rating;

  return jsonb_build_object(
    'id', v_rating.id,
    'menu_item_id', v_rating.menu_item_id,
    'stars', v_rating.stars,
    'comment', v_rating.comment
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- my_dishes_to_rate: dishes from the customer's completed orders
-- ---------------------------------------------------------------------------

create or replace function public.my_dishes_to_rate()
returns table (
  menu_item_id text,
  name_en text,
  name_ar text,
  image_url text,
  last_ordered_at timestamptz,
  my_stars smallint,
  my_comment text
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    m.id,
    m.name_en,
    m.name_ar,
    m.image_url,
    max(o.created_at),
    r.stars,
    r.comment
  from public.orders o
  join public.order_items oi on oi.order_id = o.id
  join public.menu_items m on m.id = oi.menu_item_id
  left join public.dish_ratings r
    on r.menu_item_id = m.id and r.customer_id = o.customer_id
  where o.customer_id = (select auth.uid())
    and o.status = 'completed'
  group by m.id, m.name_en, m.name_ar, m.image_url, r.stars, r.comment
  order by max(o.created_at) desc
  limit 50;
$$;

-- ---------------------------------------------------------------------------
-- Who can see and change what
-- ---------------------------------------------------------------------------

alter table public.dish_ratings enable row level security;

drop policy if exists "customers read own ratings" on public.dish_ratings;
create policy "customers read own ratings" on public.dish_ratings
  for select to authenticated
  using ((select auth.uid()) = customer_id);

drop policy if exists "admins read ratings" on public.dish_ratings;
create policy "admins read ratings" on public.dish_ratings
  for select to authenticated
  using ((select public.is_admin()));

drop policy if exists "admins hide ratings" on public.dish_ratings;
create policy "admins hide ratings" on public.dish_ratings
  for update to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

-- Customers never write to the table directly; they call rate_dish. Admins
-- can only switch is_hidden.
revoke all on public.dish_ratings from anon, authenticated;
grant select on public.dish_ratings to authenticated;
grant update (is_hidden) on public.dish_ratings to authenticated;

revoke all on function public.rate_dish(text, integer, text) from public, anon;
grant execute on function public.rate_dish(text, integer, text) to authenticated;

revoke all on function public.my_dishes_to_rate() from public, anon;
grant execute on function public.my_dishes_to_rate() to authenticated;

revoke all on all functions in schema private from public, anon, authenticated;

-- Fill in averages for any ratings that already exist (none on a first run).
do $$
declare
  v_id text;
begin
  for v_id in select distinct r.menu_item_id from public.dish_ratings r loop
    perform private.refresh_dish_rating(v_id);
  end loop;
end;
$$;
