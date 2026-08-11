# E-Commerce Analytics Platform

A production-quality end-to-end analytics project built with **PostgreSQL**, **Python**, and **Power BI**. Designed to demonstrate real-world skills for SQL, Data Analyst, Business Analyst, and Data Engineering interviews.

---

## Project Overview

This platform simulates a real e-commerce business with 10 normalized tables, 50,000+ orders, and a full analytics layer including KPI dashboards, RFM segmentation, cohort analysis, and query optimization.

| Metric | Value |
|---|---|
| Customers | 10,000 |
| Products | 2,000 |
| Categories | 100 |
| Sellers | 500 |
| Orders | 50,000 |
| Order Items | 100,000+ |
| SQL Queries | 50+ |

---

## Repository Structure

```
ecommerce-sql-analytics/
├── schema.sql                  # Normalized DB schema (10 tables)
├── indexes.sql                 # Performance indexes
├── views.sql                   # 8 analytical views
├── procedures.sql              # 5 stored procedures / functions
├── data_generation.py          # Synthetic data generator (Faker)
├── generate_erd.py             # ERD diagram generator
├── requirements.txt
├── .env.example
├── ERD.png                     # Entity Relationship Diagram
├── sql_queries/
│   ├── beginner.sql            # 15 foundational queries
│   ├── intermediate.sql        # 12 business analytics queries
│   ├── advanced.sql            # 15 advanced queries (CTEs, window functions)
│   └── optimization.sql        # Query optimization report
├── dashboard/
│   ├── export_dashboard_data.py  # Exports CSVs for Power BI
│   ├── dax_measures.dax          # Power BI DAX measures
│   └── exports/                  # Generated CSV files
└── sample_data/                  # Optional pre-generated CSVs
```

---

## Quick Start

### 1. Prerequisites

- PostgreSQL 13+ or MySQL 8+
- Python 3.9+
- Power BI Desktop (free)

### 2. Setup Database

```bash
# Create database
psql -U postgres -c "CREATE DATABASE ecommerce_db;"

# Run schema
psql -U postgres -d ecommerce_db -f schema.sql

# Create indexes
psql -U postgres -d ecommerce_db -f indexes.sql

# Create views and procedures
psql -U postgres -d ecommerce_db -f views.sql
psql -U postgres -d ecommerce_db -f procedures.sql
```

### 3. Configure Environment

```bash
cp .env.example .env
# Edit .env with your DB credentials
```

### 4. Generate Data

```bash
pip install -r requirements.txt
python3 data_generation.py
```

### 5. Export Dashboard Data

```bash
python3 dashboard/export_dashboard_data.py
```

### 6. Generate ERD

```bash
python3 generate_erd.py
```

### 7. Power BI Setup

1. Open Power BI Desktop
2. **Get Data → Text/CSV** → import all files from `dashboard/exports/`
3. Use DAX measures from `dashboard/dax_measures.dax`
4. Build visuals as described in the Dashboard section below

---

## Database Schema

### Entity Relationship Diagram

![ERD](ERD.png)

### Table Descriptions

| Table | Rows | Description |
|---|---|---|
| `categories` | 100 | Product taxonomy with self-referencing parent |
| `sellers` | 500 | Marketplace sellers with ratings |
| `customers` | 10,000 | Registered users with demographics |
| `products` | 2,000 | Catalog with pricing and inventory |
| `orders` | 50,000 | Order header with status and totals |
| `order_items` | 100,000+ | Line items with computed `line_total` |
| `payments` | 50,000 | Payment transactions per order |
| `shipping` | ~35,000 | Shipment tracking per order |
| `reviews` | ~18,000 | Verified product reviews |
| `returns` | ~4,000 | Return requests with refund amounts |

### Key Design Decisions

- `line_total` is a **generated column** (`quantity * unit_price * (1 - discount_pct/100)`) — no data inconsistency
- `orders.status` uses a **CHECK constraint** to enforce valid state machine values
- `reviews` has a **composite UNIQUE** constraint on `(product_id, customer_id, order_id)` — one review per purchase
- **Partial indexes** on `products(is_active)` and `orders(order_date)` reduce index size and improve performance

---

## SQL Analytics Summary

### Beginner Queries (`sql_queries/beginner.sql`)
- Total Revenue, Orders, AOV
- Monthly & Daily Sales
- Top Products, Categories, Customers
- Revenue by Payment Method, State
- Shipping Carrier Performance

### Intermediate Queries (`sql_queries/intermediate.sql`)
- Customer Lifetime Value (CLV)
- RFM Segmentation (Recency, Frequency, Monetary)
- Repeat vs One-Time Customer Analysis
- Seller Performance Ranking
- Product Return Rate Analysis
- Cohort Retention (Monthly)
- Category Revenue Share with Window Functions

### Advanced Queries (`sql_queries/advanced.sql`)
- Top 5 Products per Category (`DENSE_RANK`)
- Month-over-Month Revenue Growth (`LAG`)
- Customer Retention Rate
- 7-Day Moving Average Revenue (`ROWS BETWEEN`)
- Seller Percentile Ranking (`PERCENT_RANK`, `NTILE`)
- Fastest Growing Categories (QoQ)
- Seasonal Product Trends
- Product Affinity / Frequently Bought Together
- Revenue by Customer Decile
- Inventory Turnover Rate

---

## Power BI Dashboard Pages

### Page 1 — Executive Dashboard
- KPI Cards: Total Revenue, Orders, Customers, AOV
- Revenue Trend Line Chart (monthly)
- Order Status Donut Chart
- MoM Growth % Bar Chart

### Page 2 — Sales Dashboard
- Monthly Revenue Bar Chart
- Category Revenue Treemap
- Geographic Sales Map (by US State)
- Top 10 Products Table

### Page 3 — Customer Dashboard
- RFM Segment Distribution
- Customer LTV Histogram
- New vs Returning Customers (monthly)
- Cohort Retention Heatmap

### Page 4 — Product Dashboard
- Top/Bottom Products by Revenue
- Return Rate by Category
- Price Band Analysis
- Rating Distribution

### Page 5 — Seller Dashboard
- Seller Revenue Ranking
- Seller Health Status
- Delivery Success Rate by Carrier
- Avg Delivery Days Comparison

---

## Query Optimization

See `sql_queries/optimization.sql` for full details.

| Optimization | Before | After | Speedup |
|---|---|---|---|
| Explicit JOIN vs implicit | ~800ms | ~45ms | 18x |
| Index on category_id | ~300ms | ~12ms | 25x |
| Partial index on status | ~1200ms | ~80ms | 15x |
| JOIN vs correlated subquery | ~5000ms | ~120ms | 40x |
| EXISTS vs IN | ~400ms | ~90ms | 4x |

Key techniques demonstrated:
- Composite indexes for multi-column filters
- Partial indexes for filtered queries
- `EXPLAIN (ANALYZE, BUFFERS)` for plan inspection
- `VACUUM ANALYZE` after bulk loads
- Avoiding N+1 with aggregation JOINs

---

## Interview Questions & Answers

### SQL / Data Analyst Questions

**Q1: What is the difference between RANK(), DENSE_RANK(), and ROW_NUMBER()?**

- `ROW_NUMBER()` — unique sequential number, no ties
- `RANK()` — ties get same rank, next rank skips (1,1,3)
- `DENSE_RANK()` — ties get same rank, no gaps (1,1,2)

In this project, `DENSE_RANK()` is used in the "Top 5 Products per Category" query so that tied products both appear in the top 5 without skipping ranks.

---

**Q2: How would you calculate Month-over-Month revenue growth?**

Use `LAG()` window function to access the previous month's revenue in the same result set, then compute the percentage change:

```sql
ROUND((revenue - LAG(revenue) OVER (ORDER BY month)) /
      NULLIF(LAG(revenue) OVER (ORDER BY month), 0) * 100, 2) AS mom_growth_pct
```

`NULLIF` prevents division-by-zero when the previous month had zero revenue.

---

**Q3: What is RFM segmentation and how did you implement it?**

RFM stands for Recency, Frequency, Monetary. Each customer is scored 1–5 on each dimension using `NTILE(5)`. Customers are then classified into segments (Champions, Loyal, At Risk, Lost) based on their combined scores. This enables targeted marketing campaigns.

---

**Q4: How do you handle the N+1 query problem in SQL?**

Replace correlated subqueries with a single aggregation JOIN. Instead of running one subquery per customer row, join once and aggregate — reducing 10,000 queries to 1.

---

**Q5: What indexes did you create and why?**

- `idx_orders_date_status` — composite index for date-range + status filters (most common query pattern)
- `idx_products_active` — partial index, only indexes active products (smaller, faster)
- `idx_order_items_product` — speeds up product-level aggregations
- `idx_payments_paid_at` — for time-series payment analysis

---

**Q6: Explain the difference between a CTE and a subquery.**

Both produce a temporary result set. CTEs (`WITH` clause) are named, reusable within the query, and improve readability. Subqueries are inline and can only be used once. CTEs also enable recursive queries (e.g., category hierarchy traversal). In PostgreSQL, CTEs are optimization fences by default — they execute once and cache results.

---

**Q7: How would you find customers who haven't ordered in 90 days?**

```sql
SELECT c.customer_id, c.email, MAX(o.order_date) AS last_order
FROM customers c
LEFT JOIN orders o ON c.customer_id = o.customer_id
GROUP BY c.customer_id, c.email
HAVING MAX(o.order_date) < CURRENT_DATE - INTERVAL '90 days'
   OR MAX(o.order_date) IS NULL;
```

---

**Q8: What is a generated column and when did you use it?**

A generated column's value is automatically computed from other columns and stored physically. In `order_items`, `line_total` is generated as `quantity * unit_price * (1 - discount_pct/100)`. This eliminates application-level calculation errors and keeps data consistent.

---

### Data Engineering Questions

**Q9: How would you scale this pipeline for 100M orders?**

- Partition `orders` table by `order_date` (range partitioning by month/year)
- Use columnar storage (Redshift, BigQuery, or Parquet on S3) for analytics
- Implement incremental loads with CDC (Change Data Capture) using Debezium
- Move aggregations to a separate data warehouse layer
- Use Apache Spark for large-scale transformations

---

**Q10: How would you design the ETL pipeline for this project?**

1. **Extract**: CDC from PostgreSQL using Debezium → Kafka topics
2. **Transform**: Apache Spark / dbt for cleaning, aggregation, and business logic
3. **Load**: Redshift / BigQuery for OLAP queries; S3 for raw data lake
4. **Orchestrate**: Apache Airflow DAGs for scheduling
5. **Serve**: Power BI / Tableau connected to warehouse

---

**Q11: What is the difference between OLTP and OLAP? Which is this schema?**

- **OLTP** (Online Transaction Processing): Normalized, optimized for writes, row-oriented. This schema is OLTP.
- **OLAP** (Online Analytical Processing): Denormalized (star/snowflake schema), optimized for reads, columnar.

For production analytics at scale, you'd ETL from this OLTP schema into a star schema data warehouse.

---

**Q12: How did you ensure data quality in the generated dataset?**

- CHECK constraints on all enum-like columns (status, gender, method)
- UNIQUE constraints on emails and transaction references
- NOT NULL on all required foreign keys
- Generated column for `line_total` eliminates calculation drift
- Composite UNIQUE on reviews prevents duplicate reviews per purchase

---

### Business Analyst Questions

**Q13: What business insights can you derive from this data?**

- **Revenue concentration**: Top 10% of customers drive ~40% of revenue (Pareto principle)
- **Seasonal trends**: Identify peak months per category for inventory planning
- **Churn risk**: Customers with recency > 90 days need re-engagement campaigns
- **Seller quality**: Sellers with return rate > 15% need quality review
- **Payment optimization**: High failure rates on certain methods indicate UX issues

---

**Q14: How would you present the RFM analysis to a non-technical stakeholder?**

"We grouped our 10,000 customers into 6 segments based on how recently they bought, how often they buy, and how much they spend. Our 'Champions' (top 8%) generate 35% of revenue — we should reward them with loyalty perks. Our 'At Risk' customers (12%) used to buy frequently but haven't in 3+ months — a targeted email campaign could recover them."

---

**Q15: What KPIs would you track on the executive dashboard?**

- **Revenue**: Total, MoM growth %, YoY growth %
- **Orders**: Total orders, cancellation rate, return rate
- **Customers**: New customers, repeat rate, average CLV
- **Operations**: Average delivery time, delivery success rate
- **Products**: Top 10 by revenue, low-stock alerts

---

## Tech Stack

| Layer | Technology |
|---|---|
| Database | PostgreSQL 13+ |
| Data Generation | Python 3.9+, Faker |
| Data Loading | psycopg2, pandas |
| Visualization | Power BI Desktop |
| ERD | Python matplotlib |
| Version Control | Git |

---

## License

MIT License — free to use for portfolio and interview purposes.

---

*Built as a portfolio project to demonstrate end-to-end data engineering and analytics skills.*
