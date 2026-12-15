-- Sparita: 15% VAT on every order, and restaurant contact settings.
--
-- Run after 20261214000000_customers_orders_reservations.sql. Safe to run
-- more than once.
--
-- VAT: menu prices already include 15% VAT, as Saudi rules require for
-- prices shown to customers. Each order now records the VAT rate and the VAT
-- inside its total, worked out by the database from total_sar, so the amount
-- can never disagree with the order total. Existing orders get their VAT
-- filled in automatically.
--
-- Contact settings: one row the admin can edit from the app (Admin -> Contact
-- & VAT) without rebuilding: WhatsApp number, Instagram, Snapchat and TikTok
-- links, and the VAT registration number. Everyone can read it; only admins
-- can change it.

-- ---------------------------------------------------------------------------
-- VAT on orders
-- ---------------------------------------------------------------------------

alter table public.orders
  add column if not exists vat_rate_percent numeric(5,2) not null default 15
    check (vat_rate_percent >= 0 and vat_rate_percent < 100);

-- VAT included in total_sar: total x rate / (100 + rate), to the halala.
alter table public.orders
  add column if not exists vat_sar numeric(10,2)
    generated always as (
      round(total_sar * vat_rate_percent / (100 + vat_rate_percent), 2)
    ) stored;

-- The same total without VAT.
alter table public.orders
  add column if not exists total_excl_vat_sar numeric(10,2)
    generated always as (
      total_sar - round(total_sar * vat_rate_percent / (100 + vat_rate_percent), 2)
    ) stored;

-- ---------------------------------------------------------------------------
-- Restaurant contact settings (a single row)
-- ---------------------------------------------------------------------------

create table if not exists public.restaurant_settings (
  id boolean primary key default true check (id),
  -- Digits only, as wa.me needs them: 9665XXXXXXXX.
  whatsapp_number text not null default '966500000000'
    check (whatsapp_number = '' or whatsapp_number ~ '^9665[0-9]{8}$'),
  instagram_url text not null default 'https://instagram.com/sparita_pasta/'
    check (instagram_url = '' or instagram_url ~ '^https://'),
  snapchat_url text not null default 'https://snapchat.com/t/yRqUpvRM'
    check (snapchat_url = '' or snapchat_url ~ '^https://'),
  tiktok_url text not null default ''
    check (tiktok_url = '' or tiktok_url ~ '^https://'),
  -- Saudi VAT registration numbers are 15 digits that start and end with 3.
  vat_number text not null default ''
    check (vat_number = '' or vat_number ~ '^3[0-9]{13}3$'),
  updated_at timestamptz not null default now()
);

insert into public.restaurant_settings (id) values (true)
on conflict (id) do nothing;

drop trigger if exists restaurant_settings_touch_updated_at
  on public.restaurant_settings;
create trigger restaurant_settings_touch_updated_at
  before update on public.restaurant_settings
  for each row execute function private.touch_updated_at();

alter table public.restaurant_settings enable row level security;

drop policy if exists "everyone reads restaurant settings"
  on public.restaurant_settings;
create policy "everyone reads restaurant settings"
  on public.restaurant_settings
  for select to anon, authenticated
  using (true);

drop policy if exists "admins update restaurant settings"
  on public.restaurant_settings;
create policy "admins update restaurant settings"
  on public.restaurant_settings
  for update to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- Start from nothing: read for everyone, and only these columns can be
-- changed (by admins, through the policy above). No inserts or deletes.
revoke all on public.restaurant_settings from anon, authenticated;
grant select on public.restaurant_settings to anon, authenticated;
grant update (whatsapp_number, instagram_url, snapchat_url, tiktok_url, vat_number)
  on public.restaurant_settings to authenticated;
