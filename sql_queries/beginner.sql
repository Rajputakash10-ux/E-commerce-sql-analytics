-- ============================================================
-- E-Commerce Analytics - Beginner SQL Queries
-- ============================================================

-- ─── Q1. Total Revenue (non-cancelled orders) ────────────────
SELECT ROUND(SUM(total_amount), 2) AS total_revenue
FROM orders
WHERE status NOT IN ('cancelled');

-- ─── Q2. Total Orders by Status ──────────────────────────────
SELECT status, COUNT(*) AS order_count
FROM orders
GROUP BY status
ORDER BY order_count DESC;

-- ─── Q3. Average Order Value ─────────────────────────────────
SELECT ROUND(AVG(total_amount), 2) AS avg_order_value
FROM orders
WHERE status NOT IN ('cancelled');

-- ─── Q4. Monthly Sales ───────────────────────────────────────
SELECT
    TO_CHAR(order_date, 'YYYY-MM')  AS month,
    COUNT(*)                         AS total_orders,
    ROUND(SUM(total_amount), 2)      AS revenue
FROM orders
WHERE status NOT IN ('cancelled')
GROUP BY TO_CHAR(order_date, 'YYYY-MM')
ORDER BY month;

-- ─── Q5. Daily Sales (last 30 days) ──────────────────────────
SELECT
    DATE(order_date)            AS sale_date,
    COUNT(*)                    AS orders,
    ROUND(SUM(total_amount), 2) AS revenue
FROM orders
WHERE order_date >= CURRENT_DATE - INTERVAL '30 days'
  AND status NOT IN ('cancelled')
GROUP BY DATE(order_date)
ORDER BY sale_date;

-- ─── Q6. Top 10 Selling Products by Revenue ──────────────────
SELECT
    p.name                          AS product_name,
    SUM(oi.quantity)                AS units_sold,
    ROUND(SUM(oi.line_total), 2)    AS revenue
FROM order_items oi
JOIN products p ON oi.product_id = p.product_id
JOIN orders   o ON oi.order_id   = o.order_id
WHERE o.status NOT IN ('cancelled')
GROUP BY p.product_id, p.name
ORDER BY revenue DESC
LIMIT 10;

-- ─── Q7. Top 10 Categories by Revenue ────────────────────────
SELECT
    c.name                          AS category,
    COUNT(DISTINCT o.order_id)      AS orders,
    ROUND(SUM(oi.line_total), 2)    AS revenue
FROM order_items oi
JOIN products   p ON oi.product_id  = p.product_id
JOIN categories c ON p.category_id  = c.category_id
JOIN orders     o ON oi.order_id    = o.order_id
WHERE o.status NOT IN ('cancelled')
GROUP BY c.category_id, c.name
ORDER BY revenue DESC
LIMIT 10;

-- ─── Q8. Top 10 Customers by Spend ───────────────────────────
SELECT
    c.customer_id,
    c.first_name || ' ' || c.last_name AS customer_name,
    COUNT(DISTINCT o.order_id)          AS total_orders,
    ROUND(SUM(o.total_amount), 2)       AS lifetime_spend
FROM customers c
JOIN orders o ON c.customer_id = o.customer_id
WHERE o.status NOT IN ('cancelled')
GROUP BY c.customer_id, c.first_name, c.last_name
ORDER BY lifetime_spend DESC
LIMIT 10;

-- ─── Q9. Revenue by Payment Method ───────────────────────────
SELECT
    method,
    COUNT(*)                        AS transactions,
    ROUND(SUM(amount), 2)           AS total_amount
FROM payments
WHERE status = 'completed'
GROUP BY method
ORDER BY total_amount DESC;

-- ─── Q10. New Customers per Month ────────────────────────────
SELECT
    TO_CHAR(registered_at, 'YYYY-MM') AS month,
    COUNT(*)                           AS new_customers
FROM customers
GROUP BY TO_CHAR(registered_at, 'YYYY-MM')
ORDER BY month;

-- ─── Q11. Products with No Sales ─────────────────────────────
SELECT p.product_id, p.name, p.price
FROM products p
LEFT JOIN order_items oi ON p.product_id = oi.product_id
WHERE oi.item_id IS NULL AND p.is_active = TRUE;

-- ─── Q12. Average Product Rating per Category ────────────────
SELECT
    c.name                      AS category,
    ROUND(AVG(r.rating), 2)     AS avg_rating,
    COUNT(r.review_id)          AS total_reviews
FROM reviews r
JOIN products   p ON r.product_id  = p.product_id
JOIN categories c ON p.category_id = c.category_id
GROUP BY c.category_id, c.name
ORDER BY avg_rating DESC;

-- ─── Q13. Orders by State ────────────────────────────────────
SELECT
    state,
    COUNT(*)                        AS total_orders,
    ROUND(SUM(total_amount), 2)     AS revenue
FROM orders
WHERE status NOT IN ('cancelled')
GROUP BY state
ORDER BY revenue DESC;

-- ─── Q14. Return Rate by Reason ──────────────────────────────
SELECT
    reason,
    COUNT(*)                AS total_returns,
    ROUND(SUM(refund_amount), 2) AS total_refunded
FROM returns
GROUP BY reason
ORDER BY total_returns DESC;

-- ─── Q15. Shipping Carrier Performance ───────────────────────
SELECT
    carrier,
    COUNT(*)                                                    AS shipments,
    COUNT(*) FILTER (WHERE status = 'delivered')                AS delivered,
    ROUND(COUNT(*) FILTER (WHERE status = 'delivered')::NUMERIC
          / COUNT(*) * 100, 1)                                  AS success_rate_pct
FROM shipping
GROUP BY carrier
ORDER BY success_rate_pct DESC;
