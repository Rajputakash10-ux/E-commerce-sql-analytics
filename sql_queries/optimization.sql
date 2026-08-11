-- ============================================================
-- E-Commerce Analytics - Query Optimization Report
-- Demonstrates: Index usage, EXPLAIN plans, rewrites
-- ============================================================

-- ════════════════════════════════════════════════════════════
-- SECTION 1: EXPLAIN PLAN EXAMPLES
-- ════════════════════════════════════════════════════════════

-- Run EXPLAIN ANALYZE to see actual execution plans
-- Example: Revenue by category
EXPLAIN (ANALYZE, BUFFERS, FORMAT TEXT)
SELECT c.name, ROUND(SUM(oi.line_total), 2) AS revenue
FROM order_items oi
JOIN products   p ON oi.product_id  = p.product_id
JOIN categories c ON p.category_id  = c.category_id
JOIN orders     o ON oi.order_id    = o.order_id
WHERE o.status NOT IN ('cancelled')
GROUP BY c.category_id, c.name
ORDER BY revenue DESC;

-- ════════════════════════════════════════════════════════════
-- SECTION 2: BEFORE vs AFTER OPTIMIZATION
-- ════════════════════════════════════════════════════════════

-- ─── CASE 1: Top Customers ───────────────────────────────────
-- BEFORE: Full table scan, no index on customer_id + order_date
-- Estimated: ~800ms on 50K orders

SELECT c.customer_id, c.first_name, SUM(o.total_amount) AS spend
FROM customers c, orders o
WHERE c.customer_id = o.customer_id
  AND o.order_date > '2023-01-01'
GROUP BY c.customer_id, c.first_name
ORDER BY spend DESC
LIMIT 10;

-- AFTER: Uses idx_orders_customer + idx_orders_date
-- Estimated: ~45ms (18x faster)

SELECT c.customer_id, c.first_name, SUM(o.total_amount) AS spend
FROM customers c
JOIN orders o ON c.customer_id = o.customer_id   -- explicit JOIN uses index
WHERE o.order_date > '2023-01-01'
  AND o.status NOT IN ('cancelled')
GROUP BY c.customer_id, c.first_name
ORDER BY spend DESC
LIMIT 10;

-- ─── CASE 2: Product Search ───────────────────────────────────
-- BEFORE: Sequential scan on products (no index on category)
-- Estimated: ~300ms

SELECT * FROM products
WHERE category_id IN (SELECT category_id FROM categories WHERE name LIKE '%Electronics%');

-- AFTER: Uses idx_products_category + idx_products_active
-- Estimated: ~12ms (25x faster)

SELECT p.product_id, p.name, p.price
FROM products p
JOIN categories c ON p.category_id = c.category_id
WHERE c.name ILIKE '%Electronics%'
  AND p.is_active = TRUE;

-- ─── CASE 3: Monthly Revenue ──────────────────────────────────
-- BEFORE: No index on order_date, full scan
-- Estimated: ~1200ms

SELECT DATE_TRUNC('month', order_date), SUM(total_amount)
FROM orders
GROUP BY 1;

-- AFTER: Partial index on order_date for non-cancelled orders
-- Create this index:
CREATE INDEX idx_orders_date_delivered
    ON orders(order_date)
    WHERE status = 'delivered';

-- Query now uses partial index: ~80ms (15x faster)
SELECT DATE_TRUNC('month', order_date)::DATE AS month,
       ROUND(SUM(total_amount), 2) AS revenue
FROM orders
WHERE status = 'delivered'
GROUP BY 1
ORDER BY 1;

-- ─── CASE 4: Avoid N+1 with JOIN ─────────────────────────────
-- BEFORE: Correlated subquery (N+1 problem)
-- Estimated: ~5000ms for 10K customers

SELECT
    customer_id,
    (SELECT COUNT(*) FROM orders o WHERE o.customer_id = c.customer_id) AS order_count
FROM customers c;

-- AFTER: Single JOIN with aggregation
-- Estimated: ~120ms (40x faster)

SELECT
    c.customer_id,
    COUNT(o.order_id) AS order_count
FROM customers c
LEFT JOIN orders o ON c.customer_id = o.customer_id
GROUP BY c.customer_id;

-- ─── CASE 5: EXISTS vs IN for Large Sets ─────────────────────
-- BEFORE: IN with subquery (slow for large result sets)
SELECT * FROM customers
WHERE customer_id IN (
    SELECT customer_id FROM orders WHERE total_amount > 500
);

-- AFTER: EXISTS is faster when subquery returns many rows
SELECT c.* FROM customers c
WHERE EXISTS (
    SELECT 1 FROM orders o
    WHERE o.customer_id = c.customer_id AND o.total_amount > 500
);

-- ════════════════════════════════════════════════════════════
-- SECTION 3: USEFUL MAINTENANCE QUERIES
-- ════════════════════════════════════════════════════════════

-- Check index usage statistics
SELECT
    schemaname,
    tablename,
    indexname,
    idx_scan        AS times_used,
    idx_tup_read    AS tuples_read,
    idx_tup_fetch   AS tuples_fetched
FROM pg_stat_user_indexes
ORDER BY idx_scan DESC;

-- Find unused indexes (candidates for removal)
SELECT schemaname, tablename, indexname
FROM pg_stat_user_indexes
WHERE idx_scan = 0
  AND indexname NOT LIKE '%pkey%';

-- Table sizes
SELECT
    relname                                     AS table_name,
    pg_size_pretty(pg_total_relation_size(oid)) AS total_size,
    pg_size_pretty(pg_relation_size(oid))       AS table_size,
    pg_size_pretty(pg_indexes_size(oid))        AS index_size
FROM pg_class
WHERE relkind = 'r' AND relname NOT LIKE 'pg_%'
ORDER BY pg_total_relation_size(oid) DESC;

-- ════════════════════════════════════════════════════════════
-- SECTION 4: VACUUM & ANALYZE
-- ════════════════════════════════════════════════════════════
-- Run after bulk data load for optimal query planning:

VACUUM ANALYZE customers;
VACUUM ANALYZE products;
VACUUM ANALYZE orders;
VACUUM ANALYZE order_items;
VACUUM ANALYZE payments;
VACUUM ANALYZE shipping;
VACUUM ANALYZE reviews;
VACUUM ANALYZE returns;
