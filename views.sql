-- ============================================================
-- E-Commerce Analytics Platform - Views
-- ============================================================

-- ─── 1. DAILY SALES SUMMARY ──────────────────────────────────
CREATE OR REPLACE VIEW vw_daily_sales AS
SELECT
    DATE(o.order_date)              AS sale_date,
    COUNT(DISTINCT o.order_id)      AS total_orders,
    COUNT(DISTINCT o.customer_id)   AS unique_customers,
    SUM(oi.line_total)              AS gross_revenue,
    SUM(o.discount_amount)          AS total_discounts,
    SUM(oi.line_total) - SUM(o.discount_amount) AS net_revenue,
    AVG(o.total_amount)             AS avg_order_value
FROM orders o
JOIN order_items oi ON o.order_id = oi.order_id
WHERE o.status NOT IN ('cancelled')
GROUP BY DATE(o.order_date);

-- ─── 2. MONTHLY SALES SUMMARY ────────────────────────────────
CREATE OR REPLACE VIEW vw_monthly_sales AS
SELECT
    DATE_TRUNC('month', o.order_date)::DATE AS month,
    COUNT(DISTINCT o.order_id)              AS total_orders,
    COUNT(DISTINCT o.customer_id)           AS unique_customers,
    SUM(oi.line_total)                      AS gross_revenue,
    AVG(o.total_amount)                     AS avg_order_value,
    SUM(o.discount_amount)                  AS total_discounts
FROM orders o
JOIN order_items oi ON o.order_id = oi.order_id
WHERE o.status NOT IN ('cancelled')
GROUP BY DATE_TRUNC('month', o.order_date);

-- ─── 3. PRODUCT PERFORMANCE ──────────────────────────────────
CREATE OR REPLACE VIEW vw_product_performance AS
SELECT
    p.product_id,
    p.name                              AS product_name,
    c.name                              AS category_name,
    s.name                              AS seller_name,
    COUNT(DISTINCT oi.order_id)         AS total_orders,
    SUM(oi.quantity)                    AS units_sold,
    SUM(oi.line_total)                  AS total_revenue,
    AVG(r.rating)                       AS avg_rating,
    COUNT(DISTINCT r.review_id)         AS review_count,
    COUNT(DISTINCT rt.return_id)        AS return_count,
    ROUND(COUNT(DISTINCT rt.return_id)::NUMERIC /
          NULLIF(SUM(oi.quantity), 0) * 100, 2) AS return_rate_pct
FROM products p
JOIN categories c   ON p.category_id = c.category_id
JOIN sellers s      ON p.seller_id   = s.seller_id
LEFT JOIN order_items oi ON p.product_id = oi.product_id
LEFT JOIN orders o       ON oi.order_id  = o.order_id AND o.status NOT IN ('cancelled')
LEFT JOIN reviews r      ON p.product_id = r.product_id
LEFT JOIN returns rt     ON oi.item_id   = rt.item_id
GROUP BY p.product_id, p.name, c.name, s.name;

-- ─── 4. CUSTOMER LIFETIME VALUE ──────────────────────────────
CREATE OR REPLACE VIEW vw_customer_ltv AS
SELECT
    c.customer_id,
    c.first_name || ' ' || c.last_name  AS full_name,
    c.city,
    c.state,
    c.registered_at,
    COUNT(DISTINCT o.order_id)          AS total_orders,
    SUM(o.total_amount)                 AS lifetime_value,
    AVG(o.total_amount)                 AS avg_order_value,
    MIN(o.order_date)                   AS first_order_date,
    MAX(o.order_date)                   AS last_order_date,
    EXTRACT(DAY FROM MAX(o.order_date) - MIN(o.order_date)) AS customer_lifespan_days
FROM customers c
LEFT JOIN orders o ON c.customer_id = o.customer_id AND o.status NOT IN ('cancelled')
GROUP BY c.customer_id, c.first_name, c.last_name, c.city, c.state, c.registered_at;

-- ─── 5. SELLER PERFORMANCE ───────────────────────────────────
CREATE OR REPLACE VIEW vw_seller_performance AS
SELECT
    s.seller_id,
    s.name                              AS seller_name,
    s.city,
    s.state,
    s.rating                            AS seller_rating,
    COUNT(DISTINCT p.product_id)        AS total_products,
    COUNT(DISTINCT oi.order_id)         AS total_orders,
    SUM(oi.line_total)                  AS total_revenue,
    AVG(oi.line_total)                  AS avg_order_value,
    AVG(r.rating)                       AS avg_product_rating,
    COUNT(DISTINCT rt.return_id)        AS total_returns
FROM sellers s
LEFT JOIN products p    ON s.seller_id   = p.seller_id
LEFT JOIN order_items oi ON p.product_id = oi.product_id
LEFT JOIN orders o       ON oi.order_id  = o.order_id AND o.status NOT IN ('cancelled')
LEFT JOIN reviews r      ON p.product_id = r.product_id
LEFT JOIN returns rt     ON oi.item_id   = rt.item_id
GROUP BY s.seller_id, s.name, s.city, s.state, s.rating;

-- ─── 6. CATEGORY PERFORMANCE ─────────────────────────────────
CREATE OR REPLACE VIEW vw_category_performance AS
SELECT
    c.category_id,
    c.name                              AS category_name,
    COUNT(DISTINCT p.product_id)        AS total_products,
    COUNT(DISTINCT oi.order_id)         AS total_orders,
    SUM(oi.line_total)                  AS total_revenue,
    AVG(r.rating)                       AS avg_rating,
    COUNT(DISTINCT rt.return_id)        AS total_returns
FROM categories c
LEFT JOIN products p     ON c.category_id = p.category_id
LEFT JOIN order_items oi ON p.product_id  = oi.product_id
LEFT JOIN orders o       ON oi.order_id   = o.order_id AND o.status NOT IN ('cancelled')
LEFT JOIN reviews r      ON p.product_id  = r.product_id
LEFT JOIN returns rt     ON oi.item_id    = rt.item_id
GROUP BY c.category_id, c.name;

-- ─── 7. SHIPPING PERFORMANCE ─────────────────────────────────
CREATE OR REPLACE VIEW vw_shipping_performance AS
SELECT
    sh.carrier,
    COUNT(*)                            AS total_shipments,
    COUNT(*) FILTER (WHERE sh.status = 'delivered') AS delivered,
    COUNT(*) FILTER (WHERE sh.status = 'failed')    AS failed,
    ROUND(COUNT(*) FILTER (WHERE sh.status = 'delivered')::NUMERIC /
          NULLIF(COUNT(*), 0) * 100, 2) AS delivery_success_pct,
    AVG(sh.delivered_at - sh.shipped_at) AS avg_delivery_time
FROM shipping sh
GROUP BY sh.carrier;

-- ─── 8. RETURN ANALYSIS ──────────────────────────────────────
CREATE OR REPLACE VIEW vw_return_analysis AS
SELECT
    rt.reason,
    COUNT(*)                            AS total_returns,
    SUM(rt.refund_amount)               AS total_refunded,
    AVG(rt.refund_amount)               AS avg_refund,
    COUNT(*) FILTER (WHERE rt.status = 'completed') AS completed_returns,
    COUNT(*) FILTER (WHERE rt.status = 'rejected')  AS rejected_returns
FROM returns rt
GROUP BY rt.reason;
