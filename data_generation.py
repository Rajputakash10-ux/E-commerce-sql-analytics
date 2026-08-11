"""
E-Commerce Analytics Platform - Data Generation Script
Generates realistic synthetic data and loads into PostgreSQL.

Requirements:
    pip install faker psycopg2-binary pandas numpy tqdm python-dotenv
"""

import os
import random
import string
from datetime import datetime, timedelta, date

import numpy as np
import pandas as pd
import psycopg2
from faker import Faker
from psycopg2.extras import execute_values
from tqdm import tqdm
from dotenv import load_dotenv

load_dotenv()
fake = Faker("en_US")
random.seed(42)
np.random.seed(42)

# ─── DB CONFIG ────────────────────────────────────────────────
DB_CONFIG = {
    "host":     os.getenv("DB_HOST", "localhost"),
    "port":     int(os.getenv("DB_PORT", 5432)),
    "dbname":   os.getenv("DB_NAME", "ecommerce_db"),
    "user":     os.getenv("DB_USER", "postgres"),
    "password": os.getenv("DB_PASSWORD", "postgres"),
}

# ─── CONSTANTS ────────────────────────────────────────────────
N_CUSTOMERS  = 10_000
N_SELLERS    = 500
N_CATEGORIES = 100
N_PRODUCTS   = 2_000
N_ORDERS     = 50_000

CATEGORY_NAMES = [
    "Electronics", "Laptops", "Smartphones", "Tablets", "Cameras",
    "Audio", "Wearables", "Gaming", "TV & Home Theater", "Networking",
    "Clothing", "Men's Fashion", "Women's Fashion", "Kids' Clothing", "Sportswear",
    "Footwear", "Accessories", "Bags & Luggage", "Jewelry", "Watches",
    "Home & Kitchen", "Furniture", "Bedding", "Bath", "Cookware",
    "Small Appliances", "Storage", "Lighting", "Decor", "Garden",
    "Books", "Fiction", "Non-Fiction", "Textbooks", "Comics",
    "Toys & Games", "Board Games", "Action Figures", "Puzzles", "Outdoor Toys",
    "Sports & Outdoors", "Fitness", "Cycling", "Camping", "Water Sports",
    "Beauty & Personal Care", "Skincare", "Haircare", "Makeup", "Fragrances",
    "Health", "Vitamins", "Medical Devices", "Baby Care", "Dental Care",
    "Automotive", "Car Electronics", "Car Accessories", "Tools", "Tires",
    "Pet Supplies", "Dog", "Cat", "Fish", "Bird",
    "Office Products", "Stationery", "Printers", "Office Furniture", "Supplies",
    "Food & Grocery", "Snacks", "Beverages", "Organic", "International Foods",
    "Music", "Instruments", "Vinyl", "Sheet Music", "DJ Equipment",
    "Movies & TV", "Blu-ray", "DVD", "Streaming Devices", "Projectors",
    "Software", "Antivirus", "Design Software", "Games Software", "Productivity",
    "Industrial", "Safety", "Janitorial", "Lab Supplies", "Packaging",
    "Craft & Hobby", "Painting", "Knitting", "Scrapbooking", "Model Kits",
    "Travel", "Luggage", "Travel Accessories", "Maps", "Travel Guides",
    "Baby", "Strollers", "Car Seats", "Baby Monitors", "Feeding",
][:N_CATEGORIES]

CARRIERS = ["FedEx", "UPS", "USPS", "DHL", "Amazon Logistics"]
PAYMENT_METHODS = ["credit_card", "debit_card", "paypal", "bank_transfer", "wallet", "cod"]
RETURN_REASONS  = ["defective", "wrong_item", "not_as_described", "changed_mind", "other"]
ORDER_STATUSES  = ["pending", "confirmed", "shipped", "delivered", "cancelled", "returned"]
US_STATES = [
    "CA","TX","FL","NY","PA","IL","OH","GA","NC","MI",
    "NJ","VA","WA","AZ","MA","TN","IN","MO","MD","WI",
]


def get_conn():
    return psycopg2.connect(**DB_CONFIG)


def bulk_insert(conn, table: str, columns: list, rows: list, page=2000):
    sql = f"INSERT INTO {table} ({', '.join(columns)}) VALUES %s"
    with conn.cursor() as cur:
        for i in range(0, len(rows), page):
            execute_values(cur, sql, rows[i : i + page])
    conn.commit()


# ─── GENERATORS ───────────────────────────────────────────────

def gen_categories(conn):
    rows = [(name, None, fake.sentence(nb_words=6)) for name in CATEGORY_NAMES]
    bulk_insert(conn, "categories", ["name", "parent_id", "description"], rows)
    print(f"  ✓ {len(rows)} categories")
    return list(range(1, len(rows) + 1))


def gen_sellers(conn):
    rows = []
    for _ in range(N_SELLERS):
        rows.append((
            fake.company(),
            fake.unique.company_email(),
            fake.phone_number()[:20],
            fake.city(),
            random.choice(US_STATES),
            "US",
            round(random.uniform(2.5, 5.0), 2),
            fake.date_between(start_date=date(2018, 1, 1), end_date=date(2022, 12, 31)),
            True,
        ))
    bulk_insert(conn, "sellers",
        ["name","email","phone","city","state","country","rating","joined_at","is_active"], rows)
    print(f"  ✓ {len(rows)} sellers")
    return list(range(1, len(rows) + 1))


def gen_customers(conn):
    rows = []
    for _ in range(N_CUSTOMERS):
        dob = fake.date_of_birth(minimum_age=18, maximum_age=70)
        rows.append((
            fake.first_name(),
            fake.last_name(),
            fake.unique.email(),
            fake.phone_number()[:20],
            fake.city(),
            random.choice(US_STATES),
            "US",
            random.choice(["M", "F", "O"]),
            dob,
            fake.date_time_between(start_date="-4y", end_date="now"),
            True,
        ))
    bulk_insert(conn, "customers",
        ["first_name","last_name","email","phone","city","state","country",
         "gender","date_of_birth","registered_at","is_active"], rows)
    print(f"  ✓ {len(rows)} customers")
    return list(range(1, len(rows) + 1))


def gen_products(conn, seller_ids, category_ids):
    rows = []
    for _ in range(N_PRODUCTS):
        price = round(random.uniform(5, 2000), 2)
        rows.append((
            random.choice(seller_ids),
            random.choice(category_ids),
            fake.catch_phrase()[:200],
            fake.paragraph(nb_sentences=3),
            price,
            round(price * random.uniform(0.4, 0.8), 2),
            random.randint(0, 500),
            round(random.uniform(0.1, 20.0), 3),
            True,
            fake.date_time_between(start_date="-3y", end_date="-6m"),
        ))
    bulk_insert(conn, "products",
        ["seller_id","category_id","name","description","price","cost_price",
         "stock_qty","weight_kg","is_active","created_at"], rows)
    print(f"  ✓ {len(rows)} products")
    return list(range(1, len(rows) + 1))


def gen_orders_and_items(conn, customer_ids, product_ids):
    """Generate orders with realistic distributions."""
    # Fetch product prices
    with get_conn() as c2:
        with c2.cursor() as cur:
            cur.execute("SELECT product_id, price FROM products")
            price_map = {r[0]: r[1] for r in cur.fetchall()}

    order_rows, item_rows, payment_rows, shipping_rows = [], [], [], []
    order_id = 1

    # Skew: 20% customers make 60% of orders (power-law)
    weights = np.random.power(0.3, len(customer_ids))
    weights /= weights.sum()

    for _ in tqdm(range(N_ORDERS), desc="  Generating orders"):
        cust_id     = int(np.random.choice(customer_ids, p=weights))
        order_date  = fake.date_time_between(start_date="-2y", end_date="now")
        status      = random.choices(
            ORDER_STATUSES, weights=[5, 10, 15, 60, 7, 3])[0]
        state       = random.choice(US_STATES)
        n_items     = random.choices([1,2,3,4,5], weights=[40,30,15,10,5])[0]
        items       = random.sample(product_ids, min(n_items, len(product_ids)))

        discount    = round(random.uniform(0, 30), 2) if random.random() < 0.3 else 0
        shipping_c  = round(random.uniform(0, 15), 2)
        total       = sum(price_map[pid] for pid in items) - discount + shipping_c

        order_rows.append((
            cust_id, status, order_date,
            round(total, 2), round(discount, 2), round(shipping_c, 2),
            fake.city(), state, "US",
        ))

        for pid in items:
            qty  = random.randint(1, 5)
            disc = round(random.uniform(0, 20), 2) if random.random() < 0.2 else 0
            item_rows.append((order_id, pid, qty, price_map[pid], disc))

        # Payment
        paid_at = order_date + timedelta(minutes=random.randint(1, 60)) \
                  if status != "pending" else None
        pay_status = "completed" if status in ("shipped","delivered","returned") \
                     else ("refunded" if status == "returned" else "pending")
        payment_rows.append((
            order_id,
            random.choice(PAYMENT_METHODS),
            pay_status,
            round(total, 2),
            paid_at,
            "TXN-" + "".join(random.choices(string.ascii_uppercase + string.digits, k=12)),
        ))

        # Shipping
        if status in ("shipped", "delivered", "returned"):
            shipped_at = order_date + timedelta(days=random.randint(1, 3))
            est_del    = (shipped_at + timedelta(days=random.randint(2, 7))).date()
            del_at     = shipped_at + timedelta(days=random.randint(2, 10)) \
                         if status == "delivered" else None
            sh_status  = "delivered" if status == "delivered" else "shipped"
            shipping_rows.append((
                order_id,
                random.choice(CARRIERS),
                "TRK-" + "".join(random.choices(string.digits, k=12)),
                sh_status,
                shipped_at,
                est_del,
                del_at,
                round(random.uniform(3, 20), 2),
            ))

        order_id += 1

    bulk_insert(conn, "orders",
        ["customer_id","status","order_date","total_amount","discount_amount",
         "shipping_amount","city","state","country"], order_rows)
    print(f"  ✓ {len(order_rows)} orders")

    bulk_insert(conn, "order_items",
        ["order_id","product_id","quantity","unit_price","discount_pct"], item_rows)
    print(f"  ✓ {len(item_rows)} order items")

    bulk_insert(conn, "payments",
        ["order_id","method","status","amount","paid_at","transaction_ref"], payment_rows)
    print(f"  ✓ {len(payment_rows)} payments")

    bulk_insert(conn, "shipping",
        ["order_id","carrier","tracking_number","status","shipped_at",
         "estimated_delivery","delivered_at","shipping_cost"], shipping_rows)
    print(f"  ✓ {len(shipping_rows)} shipments")

    return list(range(1, order_id))


def gen_reviews(conn, product_ids, customer_ids, order_ids):
    rows = []
    sample_size = min(30_000, len(order_ids))
    sampled_orders = random.sample(order_ids, sample_size)
    seen = set()

    with get_conn() as c2:
        with c2.cursor() as cur:
            cur.execute("""
                SELECT oi.order_id, oi.product_id, o.customer_id
                FROM order_items oi
                JOIN orders o ON oi.order_id = o.order_id
                WHERE o.status = 'delivered'
                LIMIT 40000
            """)
            delivered_items = cur.fetchall()

    for order_id, product_id, customer_id in delivered_items:
        key = (product_id, customer_id, order_id)
        if key in seen:
            continue
        seen.add(key)
        if random.random() > 0.6:   # 60% review rate
            continue
        rows.append((
            product_id, customer_id, order_id,
            random.choices([1,2,3,4,5], weights=[5,8,15,35,37])[0],
            fake.sentence(nb_words=6)[:200],
            fake.paragraph(nb_sentences=2),
            True,
            fake.date_time_between(start_date="-1y", end_date="now"),
        ))

    bulk_insert(conn, "reviews",
        ["product_id","customer_id","order_id","rating","title","body",
         "is_verified","created_at"], rows)
    print(f"  ✓ {len(rows)} reviews")


def gen_returns(conn):
    with get_conn() as c2:
        with c2.cursor() as cur:
            cur.execute("""
                SELECT oi.item_id, oi.order_id, oi.line_total
                FROM order_items oi
                JOIN orders o ON oi.order_id = o.order_id
                WHERE o.status IN ('delivered','returned')
                ORDER BY RANDOM()
                LIMIT 5000
            """)
            items = cur.fetchall()

    rows = []
    for item_id, order_id, line_total in items:
        if random.random() > 0.08:   # ~8% return rate
            continue
        status = random.choices(
            ["requested","approved","rejected","completed"],
            weights=[10, 20, 10, 60])[0]
        req_at = fake.date_time_between(start_date="-1y", end_date="now")
        res_at = req_at + timedelta(days=random.randint(1, 14)) \
                 if status in ("approved","rejected","completed") else None
        rows.append((
            order_id, item_id,
            random.choice(RETURN_REASONS),
            status,
            round(float(line_total) * random.uniform(0.5, 1.0), 2),
            req_at, res_at,
        ))

    bulk_insert(conn, "returns",
        ["order_id","item_id","reason","status","refund_amount",
         "requested_at","resolved_at"], rows)
    print(f"  ✓ {len(rows)} returns")


# ─── MAIN ─────────────────────────────────────────────────────

def main():
    print("\n🚀 E-Commerce Data Generation Starting...\n")
    conn = get_conn()

    print("📦 Generating categories...")
    category_ids = gen_categories(conn)

    print("🏪 Generating sellers...")
    seller_ids = gen_sellers(conn)

    print("👥 Generating customers...")
    customer_ids = gen_customers(conn)

    print("🛍️  Generating products...")
    product_ids = gen_products(conn, seller_ids, category_ids)

    print("📋 Generating orders, items, payments & shipping...")
    order_ids = gen_orders_and_items(conn, customer_ids, product_ids)

    print("⭐ Generating reviews...")
    gen_reviews(conn, product_ids, customer_ids, order_ids)

    print("↩️  Generating returns...")
    gen_returns(conn)

    conn.close()
    print("\n✅ Data generation complete!\n")
    print("Summary:")
    print(f"  Categories : {N_CATEGORIES}")
    print(f"  Sellers    : {N_SELLERS}")
    print(f"  Customers  : {N_CUSTOMERS}")
    print(f"  Products   : {N_PRODUCTS}")
    print(f"  Orders     : {N_ORDERS}")


if __name__ == "__main__":
    main()
