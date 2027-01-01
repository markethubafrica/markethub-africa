-- MarketHub Africa: one-time Supabase setup
-- Run this whole file in Supabase Dashboard > SQL Editor > New query.
-- Uses the existing public.products, public.profiles and public.seller_verification tables.

alter table public.products
  add column if not exists city text,
  add column if not exists image_paths text[] not null default '{}',
  add column if not exists status text not null default 'pending';

alter table public.products alter column status set default 'pending';

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  country text,
  created_at timestamptz not null default now()
);

create table if not exists public.seller_verification (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references auth.users(id) on delete cascade,
  document_path text,
  status text not null default 'pending',
  created_at timestamptz not null default now()
);

alter table public.products enable row level security;
alter table public.profiles enable row level security;
alter table public.seller_verification enable row level security;

-- Public can only read approved/active listings.
drop policy if exists "MarketHub public reads active products" on public.products;
create policy "MarketHub public reads active products"
on public.products for select to anon, authenticated
using (status = 'active');

drop policy if exists "MarketHub sellers insert own pending products" on public.products;
create policy "MarketHub sellers insert own pending products"
on public.products for insert to authenticated
with check (seller_id = auth.uid() and status = 'pending');

drop policy if exists "MarketHub sellers update own products" on public.products;
create policy "MarketHub sellers update own products"
on public.products for update to authenticated
using (seller_id = auth.uid())
with check (seller_id = auth.uid());

drop policy if exists "MarketHub sellers delete own products" on public.products;
create policy "MarketHub sellers delete own products"
on public.products for delete to authenticated
using (seller_id = auth.uid());

drop policy if exists "MarketHub profiles readable" on public.profiles;
create policy "MarketHub profiles readable"
on public.profiles for select to authenticated
using (id = auth.uid());

drop policy if exists "MarketHub users create own profile" on public.profiles;
create policy "MarketHub users create own profile"
on public.profiles for insert to authenticated
with check (id = auth.uid());

drop policy if exists "MarketHub users update own profile" on public.profiles;
create policy "MarketHub users update own profile"
on public.profiles for update to authenticated
using (id = auth.uid()) with check (id = auth.uid());

drop policy if exists "MarketHub sellers submit own verification" on public.seller_verification;
create policy "MarketHub sellers submit own verification"
on public.seller_verification for insert to authenticated
with check (seller_id = auth.uid());

drop policy if exists "MarketHub sellers view own verification" on public.seller_verification;
create policy "MarketHub sellers view own verification"
on public.seller_verification for select to authenticated
using (seller_id = auth.uid());

-- Product photos are public because they belong to public marketplace listings.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('product-images', 'product-images', true, 5242880, array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public = true, file_size_limit = 5242880,
  allowed_mime_types = array['image/jpeg','image/png','image/webp'];

-- Seller verification files must remain private.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('seller-verification', 'seller-verification', false, 10485760, array['image/jpeg','image/png','image/webp','application/pdf'])
on conflict (id) do update set public = false, file_size_limit = 10485760,
  allowed_mime_types = array['image/jpeg','image/png','image/webp','application/pdf'];

drop policy if exists "MarketHub public reads product images" on storage.objects;
create policy "MarketHub public reads product images"
on storage.objects for select to anon, authenticated
using (bucket_id = 'product-images');

drop policy if exists "MarketHub sellers upload product images" on storage.objects;
create policy "MarketHub sellers upload product images"
on storage.objects for insert to authenticated
with check (bucket_id = 'product-images' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "MarketHub sellers update product images" on storage.objects;
create policy "MarketHub sellers update product images"
on storage.objects for update to authenticated
using (bucket_id = 'product-images' and (storage.foldername(name))[1] = auth.uid()::text)
with check (bucket_id = 'product-images' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "MarketHub sellers delete product images" on storage.objects;
create policy "MarketHub sellers delete product images"
on storage.objects for delete to authenticated
using (bucket_id = 'product-images' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "MarketHub sellers upload private verification" on storage.objects;
create policy "MarketHub sellers upload private verification"
on storage.objects for insert to authenticated
with check (bucket_id = 'seller-verification' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "MarketHub sellers read own private verification" on storage.objects;
create policy "MarketHub sellers read own private verification"
on storage.objects for select to authenticated
using (bucket_id = 'seller-verification' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "MarketHub sellers delete own private verification" on storage.objects;
create policy "MarketHub sellers delete own private verification"
on storage.objects for delete to authenticated
using (bucket_id = 'seller-verification' and (storage.foldername(name))[1] = auth.uid()::text);
