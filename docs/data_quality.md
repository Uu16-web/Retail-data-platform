# Data Quality Report

## Status

This report currently covers the **practice data** (`shop_practice` schema) that I built because the source database details were not available. The practice data was generated cleanly, so it has few real problems. The sections marked **To complete** must be filled in from the real `shop` source before submission.

## Checks I ran on the practice data

| Check | Query idea | Result |
|---|---|---|
| Row counts match source and staging | `count(*)` on both | Matched after each load |
| Duplicate primary keys | `group by id having count(*) > 1` | None |
| Missing keys in the fact table | Left join to dimensions | None |
| Invalid order statuses | `status not in (...)` | None |
| Zero or negative quantities | `quantity <= 0` | None |

## How I handled quality in the pipeline

| Problem type | How the pipeline handles it |
|---|---|
| Duplicates on re-run | `ON CONFLICT ... DO UPDATE` on the primary key |
| Inconsistent text | `trim`, `initcap` and `lower` when building dimensions |
| Changed rows in the source | Incremental load on `updated_at` picks up updates |
| Orphan rows | Relationship tests between fact and dimensions |
| Cancelled orders | Excluded from revenue in the analysis queries |

## To complete after loading the real source

List each problem found, with the table, an example, how many rows, and how I handled it. Look for:

- Missing values (nulls in email, city, price)
- Duplicate customers or products
- Inconsistent text (for example "lagos", "LAGOS", " Lagos ")
- Invalid numbers (negative prices, zero or negative quantities)
- Orders without items, or items without orders
- Payments that do not match order totals

## History and changing attributes

A customer's city or a product's price can change over time. This project keeps only the **latest** value in the dimensions. A stretch improvement would track history with SCD Type 2.
