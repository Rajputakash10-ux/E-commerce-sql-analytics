-- ============================================================
-- E-Commerce Analytics - Advanced SQL Queries
-- Uses: CTEs, Window Functions, CASE WHEN, Subqueries
-- ============================================================

-- ─── Q1. Top 5 Products per Category (DENSE_RANK) ────────────
WITH ranked AS (
    SELECT
        c.name                              AS category,
        p.name                              AS product,
        ROUND(SUM(oi.line_total), 2)        AS revenue,
        DENSE_RANK() OVER (
            PARTITION BY c.category_id
            ORDER BY SUM(oi.line_total) DESC
        )                                   AS rank_in_category
    FROM order_items oi
    JOIN products   p ON oi.product_id  = p.product_id
    JOIN categories c ON p.category_id  = c.category_id
    JOIN orders     o ON oi.order_id    = o.order_id
    WHERE o.status NOT IN ('cancelled')
    GROUP BY c.category_id, c.name, p.product_id, p.name
)
SELECT category, product, revenue, rank_in_category
FROM ranked
WHERE rank_in_category <= 5
ORDER BY category, rank_in_category;

-- ─── Q2. Month-over-Month Revenue Growth ─────────────────────
WITH monthly AS (
    SELECT
        DATE_TRUNC('month', order_date)::DATE   AS month,
        ROUND(SUM(total_amount), 2)              AS revenue
    FROM orders
    WHERE status NOT IN ('cancelled')
    GROUP BY DATE_TRUNC('month', order_date)
)
SELECT
    month,
    revenue,
    LAG(revenue) OVER (ORDER BY month)          AS prev_month_revenue,
    ROUND((revenue - LAG(revenue) OVER (ORDER BY month)) /
          NULLIF(LAG(revenue) OVER (ORDER BY month), 0) * 100, 2) AS mom_growth_pct,
    SUM(revenue) OVER (ORDER BY month)          AS cumulative_revenue
FROM monthly
ORDER BY month;

-- ─── Q3. Customer Retention Rate (Month-over-Month) ──────────
WITH monthly_customers AS (
    SELECT
        DATE_TRUNC('month', order_date)::DATE   AS month,
        customer_id
    FROM orders
    WHERE status NOT IN ('cancelled')
    GROUP BY 1, 2
),
retention AS (
    SELECT
        curr.month,
        COUNT(DISTINCT curr.customer_id)        AS active_customers,
        COUNT(DISTINCT prev.customer_id)        AS retained_customers
    FROM monthly_customers curr
    LEFT JOIN monthly_customers prev
        ON curr.customer_id = prev.customer_id
        AND prev.month = curr.month - INTERVAL '1 month'
    GROUP BY curr.month
)
SELECT
    month,
    active_customers,
    retained_customers,
    ROUND(retained_customers::NUMERIC /
          NULLIF(active_customers, 0) * 100, 2) AS retention_rate_pct
FROM retention
ORDER BY month;

-- ─── Q4. Running Revenue & 7-Day Moving Average ──────────────
WITH daily AS (
    SELECT
        DATE(order_date)            AS day,
        SUM(total_amount)           AS daily_revenue
    FROM orders
    WHERE status NOT IN ('cancelled')
    GROUP BY DATE(order_date)
)
SELECT
    day,
    ROUND(daily_revenue, 2)                                     AS revenue,
    ROUND(SUM(daily_revenue) OVER (ORDER BY day), 2)            AS running_total,
    ROUND(AVG(daily_revenue) OVER (
        ORDER BY day ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ), 2)                                                       AS moving_avg_7d
FROM daily
ORDER BY day;

-- ─── Q5. Best Performing Sellers (Percentile Ranking) ────────
WITH seller_stats AS (
    SELECT
        s.seller_id,
        s.name                              AS seller_name,
        ROUND(SUM(oi.line_total), 2)        AS revenue,
        COUNT(DISTINCT o.order_id)          AS orders,
        ROUND(AVG(r.rating), 2)             AS avg_rating
    FROM sellers s
    JOIN products p     ON s.seller_id  = p.seller_id
    JOIN order_items oi ON p.product_id = oi.product_id
    JOIN orders o       ON oi.order_id  = o.order_id AND o.status NOT IN ('cancelled')
    LEFT JOIN reviews r ON p.product_id = r.product_id
    GROUP BY s.seller_id, s.name
)
SELECT
    seller_name,
    revenue,
    orders,
    avg_rating,
    RANK()       OVER (ORDER BY revenue DESC)   AS revenue_rank,
    PERCENT_RANK() OVER (ORDER BY revenue)      AS revenue_percentile,
    NTILE(4)     OVER (ORDER BY revenue DESC)   AS revenue_quartile
FROM seller_stats
ORDER BY revenue DESC
LIMIT 20;

-- ─── Q6. Fastest Growing Categories (QoQ) ────────────────────
WITH quarterly AS (
    SELECT
        c.category_id,
        c.name                                          AS category,
        DATE_TRUNC('quarter', o.order_date)::DATE       AS quarter,
        ROUND(SUM(oi.line_total), 2)                    AS revenue
    FROM order_items oi
    JOIN products   p ON oi.product_id  = p.product_id
    JOIN categories c ON p.category_id  = c.category_id
    JOIN orders     o ON oi.order_id    = o.order_id
    WHERE o.status NOT IN ('cancelled')
    GROUP BY c.category_id, c.name, DATE_TRUNC('quarter', o.order_date)
)
SELECT
    category,
    quarter,
    revenue,
    LAG(revenue) OVER (PARTITION BY category_id ORDER BY quarter) AS prev_quarter,
    ROUND((revenue - LAG(revenue) OVER (PARTITION BY category_id ORDER BY quarter)) /
          NULLIF(LAG(revenue) OVER (PARTITION BY category_id ORDER BY quarter), 0) * 100, 2)
        AS qoq_growth_pct
FROM quarterly
ORDER BY qoq_growth_pct DESC NULLS LAST
LIMIT 30;

-- ─── Q7. Seasonal Product Trends ─────────────────────────────
SELECT
    c.name                                          AS category,
    EXTRACT(MONTH FROM o.order_date)::INT           AS month_num,
    TO_CHAR(o.order_date, 'Month')                  AS month_name,
    ROUND(SUM(oi.line_total), 2)                    AS revenue,
    ROUND(SUM(oi.line_total) * 100.0 /
          SUM(SUM(oi.line_total)) OVER (PARTITION BY c.category_id), 2) AS pct_of_annual
FROM order_items oi
JOIN products   p ON oi.product_id  = p.product_id
JOIN categories c ON p.category_id  = c.category_id
JOIN orders     o ON oi.order_id    = o.order_id
WHERE o.status NOT IN ('cancelled')
GROUP BY c.category_id, c.name, EXTRACT(MONTH FROM o.order_date), TO_CHAR(o.order_date, 'Month')
ORDER BY c.name, month_num;

-- ─── Q8. Customer Purchase Gap Analysis (LAG) ────────────────
WITH order_gaps AS (
    SELECT
        customer_id,
        order_date,
        LAG(order_date) OVER (PARTITION BY customer_id ORDER BY order_date) AS prev_order,
        EXTRACT(DAY FROM order_date -
            LAG(order_date) OVER (PARTITION BY customer_id ORDER BY order_date))::INT AS gap_days
    FROM orders
    WHERE status NOT IN ('cancelled')
)
SELECT
    CASE
        WHEN gap_days <= 7   THEN '0-7 days'
        WHEN gap_days <= 30  THEN '8-30 days'
        WHEN gap_days <= 90  THEN '31-90 days'
        WHEN gap_days <= 180 THEN '91-180 days'
        ELSE '180+ days'
    END                         AS gap_bucket,
    COUNT(*)                    AS occurrences,
    ROUND(AVG(gap_days), 1)     AS avg_gap_days
FROM order_gaps
WHERE gap_days IS NOT NULL
GROUP BY 1
ORDER BY MIN(gap_days);

-- ─── Q9. Product Affinity (Frequently Bought Together) ───────
SELECT
    a.product_id                AS product_a,
    pa.name                     AS product_a_name,
    b.product_id                AS product_b,
    pb.name                     AS product_b_name,
    COUNT(*)                    AS co_occurrences
FROM order_items a
JOIN order_items b  ON a.order_id = b.order_id AND a.product_id < b.product_id
JOIN products pa    ON a.product_id = pa.product_id
JOIN products pb    ON b.product_id = pb.product_id
GROUP BY a.product_id, pa.name, b.product_id, pb.name
HAVING COUNT(*) >= 5
ORDER BY co_occurrences DESC
LIMIT 20;

-- ─── Q10. Revenue Contribution by Customer Decile ────────────
WITH customer_revenue AS (
    SELECT
        customer_id,
        SUM(total_amount) AS total_spend
    FROM orders
    WHERE status NOT IN ('cancelled')
    GROUP BY customer_id
),
deciles AS (
    SELECT
        customer_id,
        total_spend,
        NTILE(10) OVER (ORDER BY total_spend DESC) AS decile
    FROM customer_revenue
)
SELECT
    decile,
    COUNT(*)                                        AS customers,
    ROUND(SUM(total_spend), 2)                      AS revenue,
    ROUND(SUM(total_spend) * 100.0 /
          SUM(SUM(total_spend)) OVER (), 2)         AS revenue_share_pct
FROM deciles
GROUP BY decile
ORDER BY decile;

-- ─── Q11. First vs Subsequent Order Value ────────────────────
WITH ranked_orders AS (
    SELECT
        customer_id,
        order_id,
        total_amount,
        ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY order_date) AS order_num
    FROM orders
    WHERE status NOT IN ('cancelled')
)
SELECT
    CASE WHEN order_num = 1 THEN 'First Order' ELSE 'Repeat Order' END AS order_type,
    COUNT(*)                        AS order_count,
    ROUND(AVG(total_amount), 2)     AS avg_value,
    ROUND(SUM(total_amount), 2)     AS total_revenue
FROM ranked_orders
GROUP BY 1;

-- ─── Q12. Seller Churn Detection ─────────────────────────────
WITH seller_last_sale AS (
    SELECT
        s.seller_id,
        s.name,
        MAX(o.order_date)::DATE AS last_sale_date,
        CURRENT_DATE - MAX(o.order_date)::DATE AS days_since_last_sale
    FROM sellers s
    JOIN products p     ON s.seller_id  = p.seller_id
    JOIN order_items oi ON p.product_id = oi.product_id
    JOIN orders o       ON oi.order_id  = o.order_id
    WHERE o.status NOT IN ('cancelled')
    GROUP BY s.seller_id, s.name
)
SELECT
    seller_id,
    name,
    last_sale_date,
    days_since_last_sale,
    CASE
        WHEN days_since_last_sale > 180 THEN 'Churned'
        WHEN days_since_last_sale > 90  THEN 'At Risk'
        WHEN days_since_last_sale > 30  THEN 'Slowing'
        ELSE 'Active'
    END AS seller_health
FROM seller_last_sale
ORDER BY days_since_last_sale DESC;

-- ─── Q13. Price Elasticity Proxy ─────────────────────────────
SELECT
    CASE
        WHEN p.price < 25    THEN 'Under $25'
        WHEN p.price < 50    THEN '$25-$50'
        WHEN p.price < 100   THEN '$50-$100'
        WHEN p.price < 250   THEN '$100-$250'
        WHEN p.price < 500   THEN '$250-$500'
        ELSE '$500+'
    END                                 AS price_band,
    COUNT(DISTINCT p.product_id)        AS products,
    SUM(oi.quantity)                    AS units_sold,
    ROUND(SUM(oi.line_total), 2)        AS revenue,
    ROUND(AVG(r.rating), 2)             AS avg_rating
FROM products p
JOIN order_items oi ON p.product_id = oi.product_id
JOIN orders o       ON oi.order_id  = o.order_id AND o.status NOT IN ('cancelled')
LEFT JOIN reviews r ON p.product_id = r.product_id
GROUP BY 1
ORDER BY MIN(p.price);

-- ─── Q14. Hourly Order Distribution ──────────────────────────
SELECT
    EXTRACT(HOUR FROM order_date)::INT  AS hour_of_day,
    COUNT(*)                            AS orders,
    ROUND(AVG(total_amount), 2)         AS avg_order_value
FROM orders
WHERE status NOT IN ('cancelled')
GROUP BY 1
ORDER BY 1;

-- ─── Q15. Inventory Turnover Rate ────────────────────────────
SELECT
    p.product_id,
    p.name,
    p.stock_qty                                     AS current_stock,
    COALESCE(SUM(oi.quantity), 0)                   AS units_sold_90d,
    ROUND(COALESCE(SUM(oi.quantity), 0)::NUMERIC /
          NULLIF(p.stock_qty, 0), 2)                AS turnover_ratio,
    CASE
        WHEN p.stock_qty = 0 THEN 'Out of Stock'
        WHEN COALESCE(SUM(oi.quantity), 0)::NUMERIC /
             NULLIF(p.stock_qty, 0) > 2 THEN 'Fast Moving'
        WHEN COALESCE(SUM(oi.quantity), 0)::NUMERIC /
             NULLIF(p.stock_qty, 0) > 0.5 THEN 'Normal'
        ELSE 'Slow Moving'
    END                                             AS stock_health
FROM products p
LEFT JOIN order_items oi ON p.product_id = oi.product_id
LEFT JOIN orders o ON oi.order_id = o.order_id
    AND o.order_date >= CURRENT_DATE - INTERVAL '90 days'
    AND o.status NOT IN ('cancelled')
WHERE p.is_active = TRUE
GROUP BY p.product_id, p.name, p.stock_qty
ORDER BY turnover_ratio DESC NULLS LAST;
