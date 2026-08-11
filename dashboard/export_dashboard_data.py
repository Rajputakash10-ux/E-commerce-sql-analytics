"""
E-Commerce Analytics - Dashboard Data Export
Exports all dashboard datasets to CSV for Power BI import.

Usage:
    python dashboard/export_dashboard_data.py
"""

import os
import pandas as pd
import psycopg2
from dotenv import load_dotenv

load_dotenv()

DB_CONFIG = {
    "host":     os.getenv("DB_HOST", "localhost"),
    "port":     int(os.getenv("DB_PORT", 5432)),
    "dbname":   os.getenv("DB_NAME", "ecommerce_db"),
    "user":     os.getenv("DB_USER", "postgres"),
    "password": os.getenv("DB_PASSWORD", "postgres"),
}

OUTPUT_DIR = os.path.join(os.path.dirname(__file__), "exports")
os.makedirs(OUTPUT_DIR, exist_ok=True)


def query_to_csv(conn, sql: str, filename: str):
    df = pd.read_sql_query(sql, conn)
    path = os.path.join(OUTPUT_DIR, filename)
    df.to_csv(path, index=False)
    print(f"  ✓ {filename} ({len(df):,} rows)")
    return df


QUERIES = {
    # ── Executive KPIs ──────────────────────────────────────
    "kpi_summary.csv": """
        SELECT
            COUNT(DISTINCT order_id)                        AS total_orders,
            COUNT(DISTINCT customer_id)                     AS total_customers,
            ROUND(SUM(total_amount), 2)                     AS total_revenue,
            ROUND(AVG(total_amount), 2)                     AS avg_order_value,
            COUNT(*) FILTER (WHERE status = 'delivered')    AS delivered_orders,
            COUNT(*) FILTER (WHERE status = 'cancelled')    AS cancelled_orders
        FROM orders
        WHERE status NOT IN ('cancelled')
    """,

    # ── Monthly Revenue ──────────────────────────────────────
    "monthly_revenue.csv": """
        SELECT
            DATE_TRUNC('month', order_date)::DATE           AS month,
            COUNT(DISTINCT order_id)                        AS orders,
            COUNT(DISTINCT customer_id)                     AS customers,
            ROUND(SUM(total_amount), 2)                     AS revenue,
            ROUND(AVG(total_amount), 2)                     AS avg_order_value
        FROM orders
        WHERE status NOT IN ('cancelled')
        GROUP BY 1
        ORDER BY 1
    """,

    # ── Daily Revenue (last 365 days) ────────────────────────
    "daily_revenue.csv": """
        SELECT
            DATE(order_date)                                AS date,
            COUNT(DISTINCT order_id)                        AS orders,
            ROUND(SUM(total_amount), 2)                     AS revenue
        FROM orders
        WHERE status NOT IN ('cancelled')
          AND order_date >= CURRENT_DATE - INTERVAL '365 days'
        GROUP BY 1
        ORDER BY 1
    """,

    # ── Category Performance ─────────────────────────────────
    "category_performance.csv": """
        SELECT
            c.name                                          AS category,
            COUNT(DISTINCT oi.order_id)                     AS orders,
            SUM(oi.quantity)                                AS units_sold,
            ROUND(SUM(oi.line_total), 2)                    AS revenue,
            ROUND(AVG(r.rating), 2)                         AS avg_rating
        FROM categories c
        JOIN products p     ON c.category_id = p.category_id
        JOIN order_items oi ON p.product_id  = oi.product_id
        JOIN orders o       ON oi.order_id   = o.order_id AND o.status NOT IN ('cancelled')
        LEFT JOIN reviews r ON p.product_id  = r.product_id
        GROUP BY c.category_id, c.name
        ORDER BY revenue DESC
    """,

    # ── Top 50 Products ──────────────────────────────────────
    "top_products.csv": """
        SELECT
            p.product_id,
            p.name                                          AS product_name,
            c.name                                          AS category,
            s.name                                          AS seller,
            SUM(oi.quantity)                                AS units_sold,
            ROUND(SUM(oi.line_total), 2)                    AS revenue,
            ROUND(AVG(r.rating), 2)                         AS avg_rating,
            COUNT(DISTINCT r.review_id)                     AS reviews
        FROM products p
        JOIN categories c    ON p.category_id = c.category_id
        JOIN sellers s       ON p.seller_id   = s.seller_id
        JOIN order_items oi  ON p.product_id  = oi.product_id
        JOIN orders o        ON oi.order_id   = o.order_id AND o.status NOT IN ('cancelled')
        LEFT JOIN reviews r  ON p.product_id  = r.product_id
        GROUP BY p.product_id, p.name, c.name, s.name
        ORDER BY revenue DESC
        LIMIT 50
    """,

    # ── Customer LTV ─────────────────────────────────────────
    "customer_ltv.csv": """
        SELECT
            c.customer_id,
            c.first_name || ' ' || c.last_name              AS customer_name,
            c.state,
            c.gender,
            COUNT(DISTINCT o.order_id)                      AS total_orders,
            ROUND(SUM(o.total_amount), 2)                   AS lifetime_value,
            ROUND(AVG(o.total_amount), 2)                   AS avg_order_value,
            MIN(o.order_date)::DATE                         AS first_order,
            MAX(o.order_date)::DATE                         AS last_order
        FROM customers c
        JOIN orders o ON c.customer_id = o.customer_id AND o.status NOT IN ('cancelled')
        GROUP BY c.customer_id, c.first_name, c.last_name, c.state, c.gender
        ORDER BY lifetime_value DESC
    """,

    # ── RFM Segments ─────────────────────────────────────────
    "rfm_segments.csv": """
        WITH rfm AS (
            SELECT
                customer_id,
                CURRENT_DATE - MAX(order_date)::DATE        AS recency,
                COUNT(DISTINCT order_id)                    AS frequency,
                ROUND(SUM(total_amount), 2)                 AS monetary
            FROM orders
            WHERE status NOT IN ('cancelled')
            GROUP BY customer_id
        ),
        scored AS (
            SELECT *,
                NTILE(5) OVER (ORDER BY recency DESC)       AS r,
                NTILE(5) OVER (ORDER BY frequency)          AS f,
                NTILE(5) OVER (ORDER BY monetary)           AS m
            FROM rfm
        )
        SELECT *,
            CASE
                WHEN r >= 4 AND f >= 4 THEN 'Champions'
                WHEN r >= 3 AND f >= 3 THEN 'Loyal'
                WHEN r >= 4 AND f < 2  THEN 'New'
                WHEN r < 2 AND f >= 3  THEN 'At Risk'
                WHEN r < 2 AND f < 2   THEN 'Lost'
                ELSE 'Potential Loyalists'
            END AS segment
        FROM scored
    """,

    # ── Seller Performance ───────────────────────────────────
    "seller_performance.csv": """
        SELECT
            s.seller_id,
            s.name                                          AS seller_name,
            s.state,
            s.rating                                        AS seller_rating,
            COUNT(DISTINCT p.product_id)                    AS products,
            COUNT(DISTINCT oi.order_id)                     AS orders,
            ROUND(SUM(oi.line_total), 2)                    AS revenue,
            ROUND(AVG(r.rating), 2)                         AS avg_product_rating,
            COUNT(DISTINCT rt.return_id)                    AS returns
        FROM sellers s
        LEFT JOIN products p     ON s.seller_id   = p.seller_id
        LEFT JOIN order_items oi ON p.product_id  = oi.product_id
        LEFT JOIN orders o       ON oi.order_id   = o.order_id AND o.status NOT IN ('cancelled')
        LEFT JOIN reviews r      ON p.product_id  = r.product_id
        LEFT JOIN returns rt     ON oi.item_id    = rt.item_id
        GROUP BY s.seller_id, s.name, s.state, s.rating
        ORDER BY revenue DESC NULLS LAST
    """,

    # ── Geographic Sales ─────────────────────────────────────
    "geographic_sales.csv": """
        SELECT
            state,
            COUNT(DISTINCT customer_id)                     AS customers,
            COUNT(DISTINCT order_id)                        AS orders,
            ROUND(SUM(total_amount), 2)                     AS revenue,
            ROUND(AVG(total_amount), 2)                     AS avg_order_value
        FROM orders
        WHERE status NOT IN ('cancelled')
        GROUP BY state
        ORDER BY revenue DESC
    """,

    # ── Shipping Performance ─────────────────────────────────
    "shipping_performance.csv": """
        SELECT
            carrier,
            COUNT(*)                                        AS shipments,
            COUNT(*) FILTER (WHERE status = 'delivered')    AS delivered,
            COUNT(*) FILTER (WHERE status = 'failed')       AS failed,
            ROUND(COUNT(*) FILTER (WHERE status = 'delivered')::NUMERIC
                  / NULLIF(COUNT(*), 0) * 100, 1)           AS success_rate_pct,
            ROUND(AVG(EXTRACT(EPOCH FROM (delivered_at - shipped_at)) / 86400)
                  FILTER (WHERE delivered_at IS NOT NULL), 1) AS avg_delivery_days
        FROM shipping
        GROUP BY carrier
    """,

    # ── Return Analysis ──────────────────────────────────────
    "return_analysis.csv": """
        SELECT
            reason,
            status,
            COUNT(*)                                        AS returns,
            ROUND(SUM(refund_amount), 2)                    AS total_refunded,
            ROUND(AVG(refund_amount), 2)                    AS avg_refund
        FROM returns
        GROUP BY reason, status
        ORDER BY returns DESC
    """,

    # ── MoM Growth ───────────────────────────────────────────
    "mom_growth.csv": """
        WITH monthly AS (
            SELECT
                DATE_TRUNC('month', order_date)::DATE       AS month,
                ROUND(SUM(total_amount), 2)                 AS revenue
            FROM orders
            WHERE status NOT IN ('cancelled')
            GROUP BY 1
        )
        SELECT
            month,
            revenue,
            LAG(revenue) OVER (ORDER BY month)              AS prev_revenue,
            ROUND((revenue - LAG(revenue) OVER (ORDER BY month)) /
                  NULLIF(LAG(revenue) OVER (ORDER BY month), 0) * 100, 2) AS mom_pct
        FROM monthly
        ORDER BY month
    """,
}


def main():
    print("\n📊 Exporting dashboard data...\n")
    conn = psycopg2.connect(**DB_CONFIG)
    for filename, sql in QUERIES.items():
        query_to_csv(conn, sql, filename)
    conn.close()
    print(f"\n✅ All exports saved to: {OUTPUT_DIR}\n")
    print("Next steps:")
    print("  1. Open Power BI Desktop")
    print("  2. Get Data → Text/CSV → select files from dashboard/exports/")
    print("  3. Build visuals using the exported tables")


if __name__ == "__main__":
    main()
