-- ============================================================
-- E-Commerce Analytics - Intermediate SQL Queries
-- ============================================================

-- ─── Q1. Customer Lifetime Value (CLV) ───────────────────────
SELECT
    c.customer_id,
    c.first_name || ' ' || c.last_name          AS customer_name,
    COUNT(DISTINCT o.order_id)                   AS total_orders,
    ROUND(SUM(o.total_amount), 2)                AS lifetime_value,
    ROUND(AVG(o.total_amount), 2)                AS avg_order_value,
    MIN(o.order_date)::DATE                      AS first_purchase,
    MAX(o.order_date)::DATE                      AS last_purchase,
    (MAX(o.order_date) - MIN(o.order_date))::INT AS lifespan_days
FROM customers c
JOIN orders o ON c.customer_id = o.customer_id
WHERE o.status NOT IN ('cancelled')
GROUP BY c.customer_id, c.first_name, c.last_name
HAVING COUNT(DISTINCT o.order_id) >= 2
ORDER BY lifetime_value DESC
LIMIT 20;

-- ─── Q2. Repeat vs One-Time Customers ────────────────────────
SELECT
    CASE WHEN order_count = 1 THEN 'One-Time'
         WHEN order_count BETWEEN 2 AND 5 THEN 'Occasional'
         ELSE 'Loyal'
    END                         AS customer_segment,
    COUNT(*)                    AS customer_count,
    ROUND(AVG(total_spend), 2)  AS avg_spend
FROM (
    SELECT
        customer_id,
        COUNT(DISTINCT order_id)    AS order_count,
        SUM(total_amount)           AS total_spend
    FROM orders
    WHERE status NOT IN ('cancelled')
    GROUP BY customer_id
) t
GROUP BY 1
ORDER BY customer_count DESC;

-- ─── Q3. RFM Customer Segmentation ───────────────────────────
WITH rfm_raw AS (
    SELECT
        customer_id,
        CURRENT_DATE - MAX(order_date)::DATE        AS recency_days,
        COUNT(DISTINCT order_id)                     AS frequency,
        ROUND(SUM(total_amount), 2)                  AS monetary
    FROM orders
    WHERE status NOT IN ('cancelled')
    GROUP BY customer_id
),
rfm_scored AS (
    SELECT *,
        NTILE(5) OVER (ORDER BY recency_days DESC)  AS r_score,
        NTILE(5) OVER (ORDER BY frequency)          AS f_score,
        NTILE(5) OVER (ORDER BY monetary)           AS m_score
    FROM rfm_raw
)
SELECT
    customer_id,
    recency_days, frequency, monetary,
    r_score, f_score, m_score,
    r_score + f_score + m_score                     AS rfm_total,
    CASE
        WHEN r_score >= 4 AND f_score >= 4 THEN 'Champions'
        WHEN r_score >= 3 AND f_score >= 3 THEN 'Loyal Customers'
        WHEN r_score >= 4 AND f_score < 2  THEN 'New Customers'
        WHEN r_score < 2 AND f_score >= 3  THEN 'At Risk'
        WHEN r_score < 2 AND f_score < 2   THEN 'Lost'
        ELSE 'Potential Loyalists'
    END                                             AS segment
FROM rfm_scored
ORDER BY rfm_total DESC;

-- ─── Q4. Seller Performance Ranking ──────────────────────────
SELECT
    s.seller_id,
    s.name                              AS seller_name,
    COUNT(DISTINCT oi.order_id)         AS total_orders,
    ROUND(SUM(oi.line_total), 2)        AS total_revenue,
    ROUND(AVG(r.rating), 2)             AS avg_rating,
    COUNT(DISTINCT rt.return_id)        AS returns,
    ROUND(COUNT(DISTINCT rt.return_id)::NUMERIC /
          NULLIF(COUNT(DISTINCT oi.item_id), 0) * 100, 2) AS return_rate_pct
FROM sellers s
JOIN products p      ON s.seller_id   = p.seller_id
JOIN order_items oi  ON p.product_id  = oi.product_id
JOIN orders o        ON oi.order_id   = o.order_id AND o.status NOT IN ('cancelled')
LEFT JOIN reviews r  ON p.product_id  = r.product_id
LEFT JOIN returns rt ON oi.item_id    = rt.item_id
GROUP BY s.seller_id, s.name
ORDER BY total_revenue DESC
LIMIT 20;

-- ─── Q5. Product Return Rate Analysis ────────────────────────
SELECT
    p.product_id,
    p.name                              AS product_name,
    c.name                              AS category,
    SUM(oi.quantity)                    AS units_sold,
    COUNT(DISTINCT rt.return_id)        AS returns,
    ROUND(COUNT(DISTINCT rt.return_id)::NUMERIC /
          NULLIF(SUM(oi.quantity), 0) * 100, 2) AS return_rate_pct
FROM products p
JOIN categories c    ON p.category_id = c.category_id
JOIN order_items oi  ON p.product_id  = oi.product_id
JOIN orders o        ON oi.order_id   = o.order_id AND o.status NOT IN ('cancelled')
LEFT JOIN returns rt ON oi.item_id    = rt.item_id
GROUP BY p.product_id, p.name, c.name
HAVING SUM(oi.quantity) > 10
ORDER BY return_rate_pct DESC
LIMIT 20;

-- ─── Q6. Average Delivery Time by Carrier ────────────────────
SELECT
    carrier,
    COUNT(*)                                                AS deliveries,
    ROUND(AVG(EXTRACT(EPOCH FROM (delivered_at - shipped_at))
              / 86400), 1)                                  AS avg_days,
    ROUND(MIN(EXTRACT(EPOCH FROM (delivered_at - shipped_at))
              / 86400), 1)                                  AS min_days,
    ROUND(MAX(EXTRACT(EPOCH FROM (delivered_at - shipped_at))
              / 86400), 1)                                  AS max_days
FROM shipping
WHERE status = 'delivered' AND delivered_at IS NOT NULL
GROUP BY carrier
ORDER BY avg_days;

-- ─── Q7. Revenue by Customer State ───────────────────────────
SELECT
    o.state,
    COUNT(DISTINCT o.customer_id)       AS customers,
    COUNT(DISTINCT o.order_id)          AS orders,
    ROUND(SUM(o.total_amount), 2)       AS revenue,
    ROUND(AVG(o.total_amount), 2)       AS avg_order_value
FROM orders o
WHERE o.status NOT IN ('cancelled')
GROUP BY o.state
ORDER BY revenue DESC;

-- ─── Q8. Cohort Retention (Monthly) ──────────────────────────
WITH cohort AS (
    SELECT
        customer_id,
        DATE_TRUNC('month', MIN(order_date))::DATE AS cohort_month
    FROM orders
    WHERE status NOT IN ('cancelled')
    GROUP BY customer_id
),
activity AS (
    SELECT
        o.customer_id,
        DATE_TRUNC('month', o.order_date)::DATE AS activity_month
    FROM orders o
    WHERE o.status NOT IN ('cancelled')
    GROUP BY o.customer_id, DATE_TRUNC('month', o.order_date)
)
SELECT
    c.cohort_month,
    EXTRACT(MONTH FROM AGE(a.activity_month, c.cohort_month))::INT AS months_since_join,
    COUNT(DISTINCT a.customer_id)                                   AS active_customers
FROM cohort c
JOIN activity a ON c.customer_id = a.customer_id
GROUP BY c.cohort_month, months_since_join
ORDER BY c.cohort_month, months_since_join;

-- ─── Q9. Category Revenue Share ──────────────────────────────
SELECT
    c.name                                          AS category,
    ROUND(SUM(oi.line_total), 2)                    AS revenue,
    ROUND(SUM(oi.line_total) * 100.0 /
          SUM(SUM(oi.line_total)) OVER (), 2)       AS revenue_share_pct
FROM order_items oi
JOIN products   p ON oi.product_id  = p.product_id
JOIN categories c ON p.category_id  = c.category_id
JOIN orders     o ON oi.order_id    = o.order_id
WHERE o.status NOT IN ('cancelled')
GROUP BY c.category_id, c.name
ORDER BY revenue DESC
LIMIT 15;

-- ─── Q10. Payment Failure Rate ───────────────────────────────
SELECT
    method,
    COUNT(*)                                                    AS total,
    COUNT(*) FILTER (WHERE status = 'failed')                   AS failed,
    ROUND(COUNT(*) FILTER (WHERE status = 'failed')::NUMERIC
          / COUNT(*) * 100, 2)                                  AS failure_rate_pct
FROM payments
GROUP BY method
ORDER BY failure_rate_pct DESC;

-- ─── Q11. Discount Impact on Revenue ─────────────────────────
SELECT
    CASE
        WHEN discount_pct = 0          THEN 'No Discount'
        WHEN discount_pct BETWEEN 1 AND 10  THEN '1-10%'
        WHEN discount_pct BETWEEN 11 AND 20 THEN '11-20%'
        ELSE '20%+'
    END                                 AS discount_band,
    COUNT(*)                            AS items,
    ROUND(SUM(line_total), 2)           AS revenue,
    ROUND(AVG(quantity), 1)             AS avg_qty
FROM order_items
GROUP BY 1
ORDER BY 3 DESC;

-- ─── Q12. Seller Revenue Trend (Last 6 Months) ───────────────
SELECT
    s.name                              AS seller_name,
    TO_CHAR(o.order_date, 'YYYY-MM')    AS month,
    ROUND(SUM(oi.line_total), 2)        AS revenue
FROM sellers s
JOIN products p     ON s.seller_id  = p.seller_id
JOIN order_items oi ON p.product_id = oi.product_id
JOIN orders o       ON oi.order_id  = o.order_id
WHERE o.status NOT IN ('cancelled')
  AND o.order_date >= CURRENT_DATE - INTERVAL '6 months'
GROUP BY s.seller_id, s.name, TO_CHAR(o.order_date, 'YYYY-MM')
ORDER BY s.name, month;
