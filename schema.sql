-- ============================================================
-- E-Commerce Analytics Platform - Database Schema
-- Compatible: PostgreSQL 13+ / MySQL 8+
-- ============================================================

-- ─────────────────────────────────────────────
-- CATEGORIES
-- ─────────────────────────────────────────────
CREATE TABLE categories (
    category_id     SERIAL PRIMARY KEY,
    name            VARCHAR(100) NOT NULL UNIQUE,
    parent_id       INT REFERENCES categories(category_id) ON DELETE SET NULL,
    description     TEXT,
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ─────────────────────────────────────────────
-- SELLERS
-- ─────────────────────────────────────────────
CREATE TABLE sellers (
    seller_id       SERIAL PRIMARY KEY,
    name            VARCHAR(150) NOT NULL,
    email           VARCHAR(150) NOT NULL UNIQUE,
    phone           VARCHAR(20),
    city            VARCHAR(100),
    state           VARCHAR(100),
    country         VARCHAR(100) DEFAULT 'US',
    rating          NUMERIC(3,2) CHECK (rating BETWEEN 0 AND 5),
    joined_at       DATE NOT NULL,
    is_active       BOOLEAN DEFAULT TRUE
);

-- ─────────────────────────────────────────────
-- CUSTOMERS
-- ─────────────────────────────────────────────
CREATE TABLE customers (
    customer_id     SERIAL PRIMARY KEY,
    first_name      VARCHAR(100) NOT NULL,
    last_name       VARCHAR(100) NOT NULL,
    email           VARCHAR(150) NOT NULL UNIQUE,
    phone           VARCHAR(20),
    city            VARCHAR(100),
    state           VARCHAR(100),
    country         VARCHAR(100) DEFAULT 'US',
    gender          CHAR(1) CHECK (gender IN ('M','F','O')),
    date_of_birth   DATE,
    registered_at   TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    is_active       BOOLEAN DEFAULT TRUE
);

-- ─────────────────────────────────────────────
-- PRODUCTS
-- ─────────────────────────────────────────────
CREATE TABLE products (
    product_id      SERIAL PRIMARY KEY,
    seller_id       INT NOT NULL REFERENCES sellers(seller_id) ON DELETE RESTRICT,
    category_id     INT NOT NULL REFERENCES categories(category_id) ON DELETE RESTRICT,
    name            VARCHAR(200) NOT NULL,
    description     TEXT,
    price           NUMERIC(10,2) NOT NULL CHECK (price > 0),
    cost_price      NUMERIC(10,2) CHECK (cost_price > 0),
    stock_qty       INT DEFAULT 0 CHECK (stock_qty >= 0),
    weight_kg       NUMERIC(6,3),
    is_active       BOOLEAN DEFAULT TRUE,
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ─────────────────────────────────────────────
-- ORDERS
-- ─────────────────────────────────────────────
CREATE TABLE orders (
    order_id        SERIAL PRIMARY KEY,
    customer_id     INT NOT NULL REFERENCES customers(customer_id) ON DELETE RESTRICT,
    status          VARCHAR(30) NOT NULL DEFAULT 'pending'
                        CHECK (status IN ('pending','confirmed','shipped','delivered','cancelled','returned')),
    order_date      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    total_amount    NUMERIC(12,2) NOT NULL CHECK (total_amount >= 0),
    discount_amount NUMERIC(10,2) DEFAULT 0,
    shipping_amount NUMERIC(8,2) DEFAULT 0,
    city            VARCHAR(100),
    state           VARCHAR(100),
    country         VARCHAR(100) DEFAULT 'US'
);

-- ─────────────────────────────────────────────
-- ORDER ITEMS
-- ─────────────────────────────────────────────
CREATE TABLE order_items (
    item_id         SERIAL PRIMARY KEY,
    order_id        INT NOT NULL REFERENCES orders(order_id) ON DELETE CASCADE,
    product_id      INT NOT NULL REFERENCES products(product_id) ON DELETE RESTRICT,
    quantity        INT NOT NULL CHECK (quantity > 0),
    unit_price      NUMERIC(10,2) NOT NULL CHECK (unit_price > 0),
    discount_pct    NUMERIC(5,2) DEFAULT 0 CHECK (discount_pct BETWEEN 0 AND 100),
    line_total      NUMERIC(12,2) GENERATED ALWAYS AS
                        (quantity * unit_price * (1 - discount_pct / 100)) STORED
);

-- ─────────────────────────────────────────────
-- PAYMENTS
-- ─────────────────────────────────────────────
CREATE TABLE payments (
    payment_id      SERIAL PRIMARY KEY,
    order_id        INT NOT NULL REFERENCES orders(order_id) ON DELETE CASCADE,
    method          VARCHAR(30) NOT NULL
                        CHECK (method IN ('credit_card','debit_card','paypal','bank_transfer','wallet','cod')),
    status          VARCHAR(20) NOT NULL DEFAULT 'pending'
                        CHECK (status IN ('pending','completed','failed','refunded')),
    amount          NUMERIC(12,2) NOT NULL CHECK (amount > 0),
    paid_at         TIMESTAMP,
    transaction_ref VARCHAR(100) UNIQUE
);

-- ─────────────────────────────────────────────
-- SHIPPING
-- ─────────────────────────────────────────────
CREATE TABLE shipping (
    shipping_id         SERIAL PRIMARY KEY,
    order_id            INT NOT NULL REFERENCES orders(order_id) ON DELETE CASCADE,
    carrier             VARCHAR(50),
    tracking_number     VARCHAR(100) UNIQUE,
    status              VARCHAR(30) DEFAULT 'processing'
                            CHECK (status IN ('processing','shipped','in_transit','delivered','failed')),
    shipped_at          TIMESTAMP,
    estimated_delivery  DATE,
    delivered_at        TIMESTAMP,
    shipping_cost       NUMERIC(8,2) DEFAULT 0
);

-- ─────────────────────────────────────────────
-- REVIEWS
-- ─────────────────────────────────────────────
CREATE TABLE reviews (
    review_id       SERIAL PRIMARY KEY,
    product_id      INT NOT NULL REFERENCES products(product_id) ON DELETE CASCADE,
    customer_id     INT NOT NULL REFERENCES customers(customer_id) ON DELETE CASCADE,
    order_id        INT REFERENCES orders(order_id) ON DELETE SET NULL,
    rating          SMALLINT NOT NULL CHECK (rating BETWEEN 1 AND 5),
    title           VARCHAR(200),
    body            TEXT,
    is_verified     BOOLEAN DEFAULT FALSE,
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (product_id, customer_id, order_id)
);

-- ─────────────────────────────────────────────
-- RETURNS
-- ─────────────────────────────────────────────
CREATE TABLE returns (
    return_id       SERIAL PRIMARY KEY,
    order_id        INT NOT NULL REFERENCES orders(order_id) ON DELETE RESTRICT,
    item_id         INT NOT NULL REFERENCES order_items(item_id) ON DELETE RESTRICT,
    reason          VARCHAR(50) CHECK (reason IN ('defective','wrong_item','not_as_described','changed_mind','other')),
    status          VARCHAR(20) DEFAULT 'requested'
                        CHECK (status IN ('requested','approved','rejected','completed')),
    refund_amount   NUMERIC(10,2),
    requested_at    TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    resolved_at     TIMESTAMP
);
