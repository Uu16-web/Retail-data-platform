-- Warehouse DDL: Retail Data Platform
-- Run in the Supabase SQL Editor, one section at a time, in order.
-- While the real source is unavailable, "shop_practice" stands in for the source.
-- When the real source is connected, replace shop_practice with src (the foreign schema for shop).

-- 1. Schemas
create schema if not exists staging;
create schema if not exists analytics;
create schema if not exists src;

-- 2. Run log (a record of every incremental load)
create table if not exists staging.run_log (
  run_id serial primary key,
  table_name text,
  run_at timestamptz default now(),
  rows_moved int,
  status text
);

-- 3. Full loads (small tables)
drop table if exists staging.categories;
create table staging.categories as select * from shop_practice.categories;

drop table if exists staging.products;
create table staging.products as select * from shop_practice.products;

drop table if exists staging.customers;
create table staging.customers as select * from shop_practice.customers;

-- 4. First load of the large tables, with primary keys for upserts
drop table if exists staging.orders;
create table staging.orders as select * from shop_practice.orders;
alter table staging.orders add primary key (order_id);

drop table if exists staging.order_items;
create table staging.order_items as select * from shop_practice.order_items;
alter table staging.order_items add primary key (order_item_id);

drop table if exists staging.payments;
create table staging.payments as select * from shop_practice.payments;
alter table staging.payments add primary key (payment_id);

-- 5. Incremental load: orders (repeat the pattern for order_items and payments)
with batch as (
  select * from shop_practice.orders
  where updated_at > (select coalesce(max(updated_at), '1970-01-01') from staging.orders)
),
ins as (
  insert into staging.orders
  select * from batch
  on conflict (order_id) do update set
    customer_id = excluded.customer_id,
    status = excluded.status,
    order_date = excluded.order_date,
    created_at = excluded.created_at,
    updated_at = excluded.updated_at
  returning 1
)
insert into staging.run_log (table_name, rows_moved, status)
select 'orders', count(*), 'success' from ins;

-- 6. Dimensions
create table analytics.dim_customer as
select row_number() over (order by customer_id) as customer_key,
       customer_id,
       initcap(trim(name)) as name,
       initcap(trim(city)) as city,
       lower(trim(email)) as email
from staging.customers;

create table analytics.dim_product as
select row_number() over (order by p.product_id) as product_key,
       p.product_id,
       trim(p.name) as product_name,
       c.name as category_name,
       p.price
from staging.products p
left join staging.categories c on c.category_id = p.category_id;

create table analytics.dim_date as
select to_char(d, 'YYYYMMDD')::int as date_key,
       d::date as full_date,
       extract(year from d)::int as year,
       extract(month from d)::int as month,
       to_char(d, 'Mon') as month_name
from generate_series('2020-01-01'::date, '2030-12-31'::date, interval '1 day') d;

-- 7. Fact table (grain: one product line on one order)
create table analytics.fact_order_items as
select oi.order_item_id as order_item_key,
       dc.customer_key,
       dp.product_key,
       to_char(o.order_date, 'YYYYMMDD')::int as date_key,
       o.order_id,
       o.status as order_status,
       oi.quantity,
       oi.unit_price,
       oi.quantity * oi.unit_price as line_revenue
from staging.order_items oi
join staging.orders o on o.order_id = oi.order_id
join analytics.dim_customer dc on dc.customer_id = o.customer_id
join analytics.dim_product dp on dp.product_id = oi.product_id;

-- 8. Seed table
create table analytics.city_region (city text primary key, region text);
insert into analytics.city_region values
  ('Lagos','South West'), ('Asaba','South South'),
  ('Abuja','North Central'), ('Benin','South South');
