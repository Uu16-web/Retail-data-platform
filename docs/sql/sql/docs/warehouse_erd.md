# Warehouse ERD

Grain: one row in `fact_order_items` is one product line on one order.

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
