# Retail Data Platform (Mobile Edition)

A small data pipeline built entirely from a phone browser. It extracts shop data, loads it into a warehouse, and turns it into a star schema for reporting.

## Approach chosen: SQL-only (Lite Track)

I chose a SQL-only approach in the Supabase SQL Editor because it needs no installs, so it can be done on a phone. Extract and load use plain SQL (`INSERT ... ON CONFLICT`), and transformations and tests are SQL tables and check queries instead of dbt.

**Current status:** the instructor's source database details were not available, so the pipeline was built and tested on practice data in a `shop_practice` schema with the same tables and columns as the shop source. Once the real details arrive, the copy steps only need to point at the real source instead of `shop_practice`.

## Architecture

```mermaid
flowchart LR
    A["Source (shop / shop_practice)"] -->|"INSERT ... SELECT"| B["staging (raw copies)"]
    B -->|"CREATE TABLE AS"| C["analytics (star schema)"]
    C --> D["5 business queries"]
```

## Warehouse ERD

```mermaid
erDiagram
    dim_customer ||--o{ fact_order_items : places
    dim_product ||--o{ fact_order_items : contains
    dim_date ||--o{ fact_order_items : on
    fact_order_items {
        int order_item_key PK
        int customer_key FK
        int product_key FK
        int date_key FK
        int order_id
        text order_status
        int quantity
        numeric unit_price
        numeric line_revenue
    }
    dim_customer {
        int customer_key PK
        int customer_id
        text name
        text city
        text email
    }
    dim_product {
        int product_key PK
        int product_id
        text product_name
        text category_name
        numeric price
    }
    dim_date {
        int date_key PK
        date full_date
        int year
        int month
        text month_name
    }
```

## Grain

One row in `fact_order_items` is **one product line on one order**.

## Design decision

I used **surrogate keys** (`customer_key`, `product_key`) on the dimensions instead of the source IDs. This keeps the warehouse independent of the source system and makes it possible to track history later (for example a customer's city changing).

## Extract and load

- **Full load** (drop and recreate): `categories`, `products`, `customers`
- **Incremental load** using `updated_at`: `orders`, `order_items`, `payments`
- **No duplicates on re-run:** `INSERT ... ON CONFLICT (primary key) DO UPDATE`
- **Run record:** every incremental run writes to `staging.run_log` (table, time, rows moved, status)
- **Proof:** I added 10 new orders and changed 3 existing ones in the source. The next run moved 13 rows, the count grew from 1000 to 1010, and re-running moved 0 rows.

## Tests

Seven SQL checks, all returning 0 failures: not null, unique (two), relationships (two), accepted values (order status), and a positive-quantity rule. A small seed table, `analytics.city_region`, maps cities to regions.

## Business questions

Five queries are saved in `sql/analysis_queries.sql`: monthly revenue vs previous month, top 5 products per category, customer lifetime value and tier, payment success rate by method, and new vs returning customers.

## How to run

1. Create a Supabase project and run the schema, run log and table scripts in `sql/`, in order.
2. Run the full loads, then the incremental loads.
3. Build the dimensions and the fact table.
4. Run the test query and the analysis queries.

## Still to do

- Connect to the real source and repeat the loads
- Show a failure and recovery on the real connection
- Complete `docs/data_quality.md` from the real data

## Rules followed

The source is only ever read. No passwords are stored in this repository.
