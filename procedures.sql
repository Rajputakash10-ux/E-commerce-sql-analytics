-- ============================================================
-- E-Commerce Analytics Platform - Stored Procedures
-- PostgreSQL 13+
-- ============================================================

-- ─── 1. GET CUSTOMER SUMMARY ─────────────────────────────────
CREATE OR REPLACE FUNCTION get_customer_summary(p_customer_id INT)
RETURNS TABLE (
    full_name           TEXT,
    total_orders        BIGINT,
    lifetime_value      NUMERIC,
    avg_order_value     NUMERIC,
    first_order_date    TIMESTAMP,
    last_order_date     TIMESTAMP,
    favourite_category  TEXT
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    WITH orders_cte AS (
        SELECT o.order_id, o.order_date, o.total_amount, oi.product_id
        FROM orders o
        JOIN order_items oi ON o.order_id = oi.order_id
        WHERE o.customer_id = p_customer_id AND o.status NOT IN ('cancelled')
    ),
    fav_cat AS (
        SELECT c.name, COUNT(*) AS cnt
        FROM orders_cte oc
        JOIN products p  ON oc.product_id  = p.product_id
        JOIN categories c ON p.category_id = c.category_id
        GROUP BY c.name ORDER BY cnt DESC LIMIT 1
    )
    SELECT
        cu.first_name || ' ' || cu.last_name,
        COUNT(DISTINCT oc.order_id),
        SUM(oc.total_amount),
        AVG(oc.total_amount),
        MIN(oc.order_date),
        MAX(oc.order_date),
        (SELECT name FROM fav_cat)
    FROM customers cu
    LEFT JOIN orders_cte oc ON TRUE
    WHERE cu.customer_id = p_customer_id
    GROUP BY cu.first_name, cu.last_name;
END;
$$;

-- ─── 2. MONTHLY REVENUE REPORT ───────────────────────────────
CREATE OR REPLACE FUNCTION get_monthly_revenue(p_year INT)
RETURNS TABLE (
    month           INT,
    month_name      TEXT,
    total_orders    BIGINT,
    gross_revenue   NUMERIC,
    net_revenue     NUMERIC,
    mom_growth_pct  NUMERIC
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    WITH monthly AS (
        SELECT
            EXTRACT(MONTH FROM o.order_date)::INT   AS m,
            TO_CHAR(o.order_date, 'Month')           AS mname,
            COUNT(DISTINCT o.order_id)               AS orders,
            SUM(oi.line_total)                       AS gross,
            SUM(oi.line_total) - SUM(o.discount_amount) AS net
        FROM orders o
        JOIN order_items oi ON o.order_id = oi.order_id
        WHERE EXTRACT(YEAR FROM o.order_date) = p_year
          AND o.status NOT IN ('cancelled')
        GROUP BY EXTRACT(MONTH FROM o.order_date), TO_CHAR(o.order_date, 'Month')
    )
    SELECT
        m, mname, orders, gross, net,
        ROUND((gross - LAG(gross) OVER (ORDER BY m)) /
              NULLIF(LAG(gross) OVER (ORDER BY m), 0) * 100, 2)
    FROM monthly
    ORDER BY m;
END;
$$;

-- ─── 3. PRODUCT RESTOCK ALERT ────────────────────────────────
CREATE OR REPLACE FUNCTION get_low_stock_products(p_threshold INT DEFAULT 10)
RETURNS TABLE (
    product_id      INT,
    product_name    TEXT,
    seller_name     TEXT,
    stock_qty       INT,
    units_sold_30d  BIGINT
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    SELECT
        p.product_id,
        p.name::TEXT,
        s.name::TEXT,
        p.stock_qty,
        COALESCE(SUM(oi.quantity), 0)::BIGINT
    FROM products p
    JOIN sellers s ON p.seller_id = s.seller_id
    LEFT JOIN order_items oi ON p.product_id = oi.product_id
    LEFT JOIN orders o ON oi.order_id = o.order_id
        AND o.order_date >= CURRENT_DATE - INTERVAL '30 days'
    WHERE p.stock_qty <= p_threshold AND p.is_active = TRUE
    GROUP BY p.product_id, p.name, s.name, p.stock_qty
    ORDER BY p.stock_qty ASC;
END;
$$;

-- ─── 4. PROCESS RETURN ───────────────────────────────────────
CREATE OR REPLACE PROCEDURE process_return(
    p_order_id      INT,
    p_item_id       INT,
    p_reason        VARCHAR,
    p_refund_amount NUMERIC
) LANGUAGE plpgsql AS $$
BEGIN
    INSERT INTO returns (order_id, item_id, reason, status, refund_amount)
    VALUES (p_order_id, p_item_id, p_reason, 'requested', p_refund_amount);

    UPDATE orders SET status = 'returned' WHERE order_id = p_order_id;

    UPDATE payments
    SET status = 'refunded'
    WHERE order_id = p_order_id AND status = 'completed';

    COMMIT;
END;
$$;

-- ─── 5. SELLER SCORECARD ─────────────────────────────────────
CREATE OR REPLACE FUNCTION get_seller_scorecard(p_seller_id INT)
RETURNS TABLE (
    seller_name         TEXT,
    total_products      BIGINT,
    total_orders        BIGINT,
    total_revenue       NUMERIC,
    avg_rating          NUMERIC,
    return_rate_pct     NUMERIC,
    delivery_success_pct NUMERIC
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    SELECT
        s.name::TEXT,
        COUNT(DISTINCT p.product_id),
        COUNT(DISTINCT o.order_id),
        SUM(oi.line_total),
        ROUND(AVG(r.rating), 2),
        ROUND(COUNT(DISTINCT rt.return_id)::NUMERIC /
              NULLIF(COUNT(DISTINCT oi.item_id), 0) * 100, 2),
        ROUND(COUNT(sh.shipping_id) FILTER (WHERE sh.status = 'delivered')::NUMERIC /
              NULLIF(COUNT(sh.shipping_id), 0) * 100, 2)
    FROM sellers s
    JOIN products p      ON s.seller_id   = p.seller_id
    LEFT JOIN order_items oi ON p.product_id = oi.product_id
    LEFT JOIN orders o       ON oi.order_id  = o.order_id AND o.status NOT IN ('cancelled')
    LEFT JOIN reviews r      ON p.product_id = r.product_id
    LEFT JOIN returns rt     ON oi.item_id   = rt.item_id
    LEFT JOIN shipping sh    ON o.order_id   = sh.order_id
    WHERE s.seller_id = p_seller_id
    GROUP BY s.name;
END;
$$;
