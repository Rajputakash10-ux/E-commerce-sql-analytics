-- ============================================================
-- E-Commerce Analytics Platform - Indexes
-- ============================================================

-- ─── CUSTOMERS ───────────────────────────────────────────────
CREATE INDEX idx_customers_email        ON customers(email);
CREATE INDEX idx_customers_state        ON customers(state);
CREATE INDEX idx_customers_registered   ON customers(registered_at);

-- ─── PRODUCTS ────────────────────────────────────────────────
CREATE INDEX idx_products_category      ON products(category_id);
CREATE INDEX idx_products_seller        ON products(seller_id);
CREATE INDEX idx_products_price         ON products(price);
CREATE INDEX idx_products_active        ON products(is_active) WHERE is_active = TRUE;

-- ─── ORDERS ──────────────────────────────────────────────────
CREATE INDEX idx_orders_customer        ON orders(customer_id);
CREATE INDEX idx_orders_date            ON orders(order_date);
CREATE INDEX idx_orders_status          ON orders(status);
CREATE INDEX idx_orders_date_status     ON orders(order_date, status);   -- composite

-- ─── ORDER ITEMS ─────────────────────────────────────────────
CREATE INDEX idx_order_items_order      ON order_items(order_id);
CREATE INDEX idx_order_items_product    ON order_items(product_id);

-- ─── PAYMENTS ────────────────────────────────────────────────
CREATE INDEX idx_payments_order         ON payments(order_id);
CREATE INDEX idx_payments_status        ON payments(status);
CREATE INDEX idx_payments_paid_at       ON payments(paid_at);

-- ─── SHIPPING ────────────────────────────────────────────────
CREATE INDEX idx_shipping_order         ON shipping(order_id);
CREATE INDEX idx_shipping_status        ON shipping(status);
CREATE INDEX idx_shipping_delivered     ON shipping(delivered_at);

-- ─── REVIEWS ─────────────────────────────────────────────────
CREATE INDEX idx_reviews_product        ON reviews(product_id);
CREATE INDEX idx_reviews_customer       ON reviews(customer_id);
CREATE INDEX idx_reviews_rating         ON reviews(rating);

-- ─── RETURNS ─────────────────────────────────────────────────
CREATE INDEX idx_returns_order          ON returns(order_id);
CREATE INDEX idx_returns_status         ON returns(status);

-- ─── SELLERS ─────────────────────────────────────────────────
CREATE INDEX idx_sellers_rating         ON sellers(rating);
CREATE INDEX idx_sellers_country        ON sellers(country);
