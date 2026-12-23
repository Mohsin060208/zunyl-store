-- =====================================================================================
--  MULTI-BRAND STORE – COMPLETE DATABASE SCRIPT
--  Run the WHOLE script in Supabase → SQL Editor → New query → Run.
--  Safe on a brand-new project AND on a project that already has an older version:
--  it creates what is missing, adds missing columns, refreshes policies and never
--  overwrites data you have already entered.
-- =====================================================================================

-- ---------- 1. Tables ----------
create table if not exists brands(
  id uuid primary key default gen_random_uuid(),
  slug text unique not null,
  name text not null,
  created_at timestamptz not null default now()
);
alter table brands add column if not exists name_ur text;             -- optional Urdu title (hidden on site if empty)
alter table brands add column if not exists slogan text;
alter table brands add column if not exists whatsapp text;            -- digits with country code, e.g. 923356317319
alter table brands add column if not exists phone text;
alter table brands add column if not exists address text;
alter table brands add column if not exists about_title text;
alter table brands add column if not exists about_text text;
alter table brands add column if not exists footer_text text;
alter table brands add column if not exists perks text[];             -- highlights under the banner
alter table brands add column if not exists restock_note text;        -- e.g. "Usually ready in 5–7 days"
alter table brands add column if not exists delivery_charge numeric;     -- optional flat delivery charge (blank or 0 = free)
alter table brands add column if not exists free_delivery_min numeric;   -- optional order subtotal that makes delivery free (blank = always charge)
alter table brands add column if not exists instagram_url text;
alter table brands add column if not exists tiktok_url text;
alter table brands add column if not exists facebook_url text;
alter table brands add column if not exists theme jsonb;               -- brand colors: {"light":{bg,card,text,accent,on},"dark":{...}}; null = built-in default theme
alter table brands add column if not exists logo_url text;
alter table brands add column if not exists banner_url text;
alter table brands add column if not exists banner_mobile_url text;

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'brands_delivery_nonneg') then
    alter table brands add constraint brands_delivery_nonneg
      check ((delivery_charge is null or delivery_charge >= 0) and (free_delivery_min is null or free_delivery_min >= 0));
  end if;
end $$;

create table if not exists categories(
  id uuid primary key default gen_random_uuid(),
  name text not null,
  sort int not null default 0
);
alter table categories add column if not exists brand_id uuid references brands(id) on delete cascade;
alter table categories add column if not exists name_ur text;
alter table categories add column if not exists tagline text;
alter table categories add column if not exists image_url text;

create table if not exists products(
  id uuid primary key default gen_random_uuid(),
  category_id uuid not null references categories(id) on delete cascade,
  name text not null,
  created_at timestamptz not null default now()
);
alter table products add column if not exists name_ur text;
alter table products add column if not exists description text;
alter table products add column if not exists code text;               -- optional product code / SKU (shown on the tile, in the cart and in the order message)
alter table products add column if not exists brand_name text;         -- optional: the maker of this product (not the store brand)
alter table products add column if not exists price numeric;
alter table products add column if not exists discounted_price numeric;
alter table products add column if not exists image_url text;
alter table products add column if not exists stock integer not null default 0;                -- units you hold; never shown to customers
alter table products add column if not exists colors jsonb not null default '[]'::jsonb;                  -- [{"name":"Maroon","hex":"#800020"}, ...] colors the customer can choose from
alter table products add column if not exists images jsonb not null default '[]'::jsonb;                  -- list of photo URLs; the first is the main photo (image_url mirrors it)
alter table products add column if not exists can_restock boolean not null default true;       -- at 0 stock: true = "Available on request", false = "Currently unavailable"

do $$
begin
  -- older versions used an in_stock flag: keep those products orderable, then drop the flag
  if exists (select 1 from information_schema.columns
             where table_schema = 'public' and table_name = 'products' and column_name = 'in_stock') then
    update products set stock = 10 where in_stock and stock = 0;
    alter table products drop column in_stock;
  end if;
  if not exists (select 1 from pg_constraint where conname = 'products_stock_nonneg') then
    alter table products add constraint products_stock_nonneg check (stock >= 0);
  end if;
end $$;

-- Colors: every color of a product is a row with its own photos and its own stock.
create table if not exists product_variants(
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references products(id) on delete cascade,
  name text not null,
  hex text not null,                                   -- "#800020"
  images jsonb not null default '[]'::jsonb,           -- this color's photos; the first is its main photo
  stock integer not null default 0,
  can_restock boolean not null default true,           -- at 0 stock: true = "Available on request", false = "Currently unavailable"
  sort int not null default 0,
  created_at timestamptz not null default now()
);
do $$
begin
  -- tables created by the previous version: add the column once and start from each product's own setting
  if not exists (select 1 from information_schema.columns
                 where table_schema = 'public' and table_name = 'product_variants' and column_name = 'can_restock') then
    alter table product_variants add column can_restock boolean not null default true;
    update product_variants v set can_restock = p.can_restock from products p where p.id = v.product_id;
  end if;
end $$;
create index if not exists product_variants_product on product_variants(product_id);
create unique index if not exists product_variants_product_hex on product_variants(product_id, hex);
do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'product_variants_stock_nonneg') then
    alter table product_variants add constraint product_variants_stock_nonneg check (stock >= 0);
  end if;
end $$;

-- products created before multi-photo support: turn their single photo into a one-item gallery
-- (skip products that already have color variants, where image_url only mirrors the first color's main photo)
update products set images = jsonb_build_array(image_url)
where image_url is not null
  and images = '[]'::jsonb
  and not exists (select 1 from product_variants v where v.product_id = products.id);

-- ---------- 2. Security (everyone can read, only signed-in admin can write) ----------
alter table brands enable row level security;
alter table categories enable row level security;
alter table products enable row level security;
alter table product_variants enable row level security;

drop policy if exists "public read brands" on brands;
drop policy if exists "public read cats" on categories;
drop policy if exists "public read prods" on products;
drop policy if exists "admin write brands" on brands;
drop policy if exists "admin write cats" on categories;
drop policy if exists "admin write prods" on products;
drop policy if exists "public read variants" on product_variants;
drop policy if exists "admin write variants" on product_variants;
create policy "public read brands" on brands for select using (true);
create policy "public read cats" on categories for select using (true);
create policy "public read prods" on products for select using (true);
create policy "admin write brands" on brands for all to authenticated using (true) with check (true);
create policy "admin write cats" on categories for all to authenticated using (true) with check (true);
create policy "admin write prods" on products for all to authenticated using (true) with check (true);
create policy "public read variants" on product_variants for select using (true);
create policy "admin write variants" on product_variants for all to authenticated using (true) with check (true);

-- ---------- 3. Photo storage ----------
insert into storage.buckets(id, name, public) values ('products', 'products', true) on conflict (id) do nothing;
drop policy if exists "public read images" on storage.objects;
drop policy if exists "admin upload images" on storage.objects;
drop policy if exists "admin update images" on storage.objects;
drop policy if exists "admin delete images" on storage.objects;
create policy "public read images" on storage.objects for select using (bucket_id = 'products');
create policy "admin upload images" on storage.objects for insert to authenticated with check (bucket_id = 'products');
create policy "admin update images" on storage.objects for update to authenticated using (bucket_id = 'products');
create policy "admin delete images" on storage.objects for delete to authenticated using (bucket_id = 'products');

-- ---------- 4. Data migration + starter data ----------
-- Old-style colors (a plain list on the product) become real variants: they keep the product's photos and stock,
-- and can then be given their own photos and stock in the admin app. Runs only for products without variants.
insert into product_variants(product_id, name, hex, images, stock, can_restock, sort)
select p.id, coalesce(nullif(trim(t.c ->> 'name'), ''), lower(t.c ->> 'hex')), lower(t.c ->> 'hex'),
       p.images, p.stock, p.can_restock, (t.ord - 1)::int
from products p
cross join lateral jsonb_array_elements(p.colors) with ordinality as t(c, ord)
where jsonb_typeof(p.colors) = 'array'
  and (t.c ->> 'hex') ~* '^#[0-9a-f]{6}$'
  and not exists (select 1 from product_variants v where v.product_id = p.id)
on conflict do nothing;
update products set colors = '[]'::jsonb
where colors <> '[]'::jsonb and exists (select 1 from product_variants v where v.product_id = products.id);

-- ---------- Starter data: ZUNYL by Basher (this brand used to be called "Malabis") ----------
-- 1) A brand that still has the old slug "malabis" is renamed IN PLACE: all its categories, products, colors and photos
--    stay. Only the name/slug/text change, and the old Malabis logo and banner links are cleared (upload the new ones
--    in the admin app). This runs only once, and only if no "zunyl" brand exists yet.
update brands set
  slug = 'zunyl', name = 'ZUNYL by Basher', name_ur = null,
  about_text = replace(about_text, 'Malabis', 'ZUNYL by Basher'),
  logo_url = null, banner_url = null, banner_mobile_url = null
where slug = 'malabis' and not exists (select 1 from brands where slug = 'zunyl');

-- 2) On a brand-new database the brand row is created. It is never overwritten or refilled on re-runs.
insert into brands(slug, name, slogan, whatsapp, phone, address, about_title, about_text, footer_text, restock_note, delivery_charge, free_delivery_min, perks)
values ('zunyl', 'ZUNYL by Basher', 'Fabrics that speak your style', '923356317319', '0335 6317319',
        E'House # 46, Street # 3, Block I\nNear Red Wood Girls Campus\nNew City Phase 2, Wah Cantt',
        'More Than Fabric',
        'ZUNYL by Basher brings you premium unstitched suits with fresh, unique prints for every occasion. Same fabric, different stories – yours.',
        'QUALITY | COMFORT | ELEGANCE', 'Usually ready in 5–7 days', 300, 5000,
        array['Premium Quality','Latest Designs','Affordable Prices','Because You Deserve The Best'])
on conflict (slug) do nothing;

-- only the newest fields get defaults on an existing brand (other empty fields can be filled in the admin app)
update brands set restock_note = 'Usually ready in 5–7 days' where slug = 'zunyl' and restock_note is null;
update brands set delivery_charge = 300 where slug = 'zunyl' and delivery_charge is null;
update brands set free_delivery_min = 5000 where slug = 'zunyl' and free_delivery_min is null;

-- categories that exist from an older version without a brand belong to ZUNYL
update categories set brand_id = (select id from brands where slug = 'zunyl') where brand_id is null;

insert into categories(brand_id, name, name_ur, tagline, sort)
select b.id, v.name, v.name_ur, v.tagline, v.sort
from brands b,
     (values
       ('3 PC Khaddar Suits',          '3 پیس کھدر سوٹس',        'Light | Breathable | Stylish',          1),
       ('3 PC Linen Suits',            '3 پیس لینن سوٹس',        'Comfortable | Elegant | Classy',        2),
       ('2 PC Khaddar Suits',          '2 پیس کھدر سوٹس',        'Trendy | Lightweight | Everyday Wear',  3),
       ('2 PC Linen Suits',            '2 پیس لینن سوٹس',        'Soft | Sophisticated | Timeless',       4),
       ('All Over Printed Collection', 'آل اوور پرنٹڈ کلیکشن',   'Vibrant Prints | Unique Designs',       5)
     ) as v(name, name_ur, tagline, sort)
where b.slug = 'zunyl'
  and not exists (select 1 from categories c where c.brand_id = b.id);

-- ---------- Starter data: Hijab Heaven (second brand) ----------
insert into brands(slug, name, slogan, whatsapp, phone, about_title, about_text, footer_text,
                   instagram_url, tiktok_url, delivery_charge, free_delivery_min, perks, theme)
values ('hijab-heaven', 'Hijab Heaven', 'Rooted in modesty, reaching for Jannah.', '923176355060', '0317 6355060',
        'Heaven-bound in hijab',
        'We deal in Hijabs, Naqabs & Accessories — quality pieces at affordable, negotiable prices.',
        'MODESTY · BEAUTY · ELEGANCE',
        'https://www.instagram.com/hijab_heaven6', 'https://www.tiktok.com/@hijabheaven6',
        300, 5000,
        array['Quality Pieces','Affordable Prices','Negotiable Prices','Order on WhatsApp'],
        '{"light":{"bg":"#fbf7ee","card":"#ffffff","text":"#3a2a2f","accent":"#9c3d56","on":"#ffffff"},
          "dark":{"bg":"#241a1f","card":"#33242b","text":"#f6ebe6","accent":"#f0b7c3","on":"#2a1a22"}}'::jsonb)
on conflict (slug) do nothing;

update brands set delivery_charge = 300 where slug = 'hijab-heaven' and delivery_charge is null;
update brands set free_delivery_min = 5000 where slug = 'hijab-heaven' and free_delivery_min is null;

insert into categories(brand_id, name, sort)
select b.id, v.name, v.sort
from brands b,
     (values ('Hijabs', 1), ('Naqabs', 2), ('Gift Boxes', 3), ('Accessories', 4)) as v(name, sort)
where b.slug = 'hijab-heaven'
  and not exists (select 1 from categories c where c.brand_id = b.id);

-- ---------- Starter data: Turaabi Fabrics (third brand) ----------
insert into brands(slug, name, slogan, whatsapp, phone, address, about_title, about_text, footer_text, restock_note, delivery_charge, free_delivery_min, perks)
values ('turaabi', 'Turaabi Fabrics', 'Premium Fabrics for Elegant You', '923206648419', '0320 6648419',
        E'House # 440, Ali Street, Block C, Millat Town, Faisalabad',
        'More Than Fabric',
        'Turaabi Fabrics brings you premium unstitched suits with fresh, unique prints for every occasion. Same fabric, different stories – yours.',
        'STYLE | COMFORT | TRUST', 'Usually ready in 5–7 days', 300, 5000,
        array['Premium Quality','Latest Designs','Affordable Prices','Because You Deserve The Best'])
on conflict (slug) do nothing;

update brands set restock_note = 'Usually ready in 5–7 days' where slug = 'turaabi' and restock_note is null;
update brands set delivery_charge = 300 where slug = 'turaabi' and delivery_charge is null;
update brands set free_delivery_min = 5000 where slug = 'turaabi' and free_delivery_min is null;

insert into categories(brand_id, name, name_ur, tagline, sort)
select b.id, v.name, v.name_ur, v.tagline, v.sort
from brands b,
     (values
       ('3 PC Khaddar Suits',          '3 پیس کھدر سوٹس',        'Light | Breathable | Stylish',          1),
       ('3 PC Linen Suits',            '3 پیس لینن سوٹس',        'Comfortable | Elegant | Classy',        2),
       ('2 PC Khaddar Suits',          '2 پیس کھدر سوٹس',        'Trendy | Lightweight | Everyday Wear',  3),
       ('2 PC Linen Suits',            '2 پیس لینن سوٹس',        'Soft | Sophisticated | Timeless',       4),
       ('All Over Printed Collection', 'آل اوور پرنٹڈ کلیکشن',   'Vibrant Prints | Unique Designs',       5)
     ) as v(name, name_ur, tagline, sort)
where b.slug = 'turaabi'
  and not exists (select 1 from categories c where c.brand_id = b.id);

alter table categories alter column brand_id set not null;
