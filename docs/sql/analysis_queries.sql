-- Analysis queries: Retail Data Platform
-- Run against the analytics and staging schemas.

-- Q1. Monthly revenue and change vs previous month
-- Interpretation: Revenue rises unevenly from month to month, so growth is not steady.
with monthly as (
  select date_trunc('month', d.full_date) as month, sum(f.line_revenue) as revenue
  from analytics.fact_order_items f
  join analytics.dim_date d on d.date_key = f.date_key
  where f.order_status <> 'cancelled'
  group by 1
)
select month::date, round(revenue, 2) as revenue,
       round(revenue - lag(revenue) over (order by month), 2) as change_vs_prev_month
from monthly
order by month;

-- Q2. Top 5 products by revenue within each category
-- Interpretation: A small set of products brings in most of the revenue within each category.
with ranked as (
  select p.category_name, p.product_name, sum(f.line_revenue) as revenue,
         rank() over (partition by p.category_name order by sum(f.line_revenue) desc) as rnk
  from analytics.fact_order_items f
  join analytics.dim_product p on p.product_key = f.product_key
  where f.order_status <> 'cancelled'
  group by p.category_name, p.product_name
)
select category_name, product_name, round(revenue, 2) as revenue, rnk
from ranked
where rnk <= 5
order by category_name, rnk;

-- Q3. Customer lifetime value and tier
-- Interpretation: The highest-spending customers sit in the Gold tier, with the rest in Silver and Bronze.
with ltv as (
  select c.customer_id, c.name, sum(f.line_revenue) as lifetime_value
  from analytics.fact_order_items f
  join analytics.dim_customer c on c.customer_key = f.customer_key
  where f.order_status <> 'cancelled'
  group by c.customer_id, c.name
)
select customer_id, name, round(lifetime_value, 2) as lifetime_value,
       case ntile(3) over (order by lifetime_value desc)
         when 1 then 'Gold' when 2 then 'Silver' else 'Bronze' end as tier
from ltv
order by lifetime_value desc;

-- Q4. Payment success rate by method
-- Interpretation: Success rates are similar across methods, with small differences between them.
select method,
       count(*) as attempts,
       count(*) filter (where status = 'success') as successes,
       round(100.0 * count(*) filter (where status = 'success') / count(*), 1) as success_rate_pct
from staging.payments
group by method
order by success_rate_pct desc;

-- Q5. New vs returning customers each month
-- Interpretation: Returning customers grow over time, so more shoppers come back for repeat purchases.
with first_order as (
  select customer_id, date_trunc('month', min(order_date)) as first_month
  from staging.orders
  group by customer_id
),
monthly as (
  select distinct customer_id, date_trunc('month', order_date) as month
  from staging.orders
)
select m.month::date,
       count(*) filter (where m.month = f.first_month) as new_customers,
       count(*) filter (where m.month > f.first_month) as returning_customers
from monthly m
join first_order f on f.customer_id = m.customer_id
group by m.month
order by m.month;
