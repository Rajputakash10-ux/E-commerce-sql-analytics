"""
E-Commerce Analytics - ER Diagram Generator
Generates a professional ERD using matplotlib.

Requirements:
    pip install matplotlib
"""

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.patches as mpatches
from matplotlib.patches import FancyBboxPatch, FancyArrowPatch

# ─── TABLE DEFINITIONS ────────────────────────────────────────
TABLES = {
    "categories":  ["PK category_id", "name", "parent_id (FK)", "description"],
    "sellers":     ["PK seller_id", "name", "email", "city", "state", "rating"],
    "customers":   ["PK customer_id", "first_name", "last_name", "email", "state", "gender"],
    "products":    ["PK product_id", "FK seller_id", "FK category_id", "name", "price", "stock_qty"],
    "orders":      ["PK order_id", "FK customer_id", "status", "order_date", "total_amount"],
    "order_items": ["PK item_id", "FK order_id", "FK product_id", "quantity", "unit_price", "line_total"],
    "payments":    ["PK payment_id", "FK order_id", "method", "status", "amount", "paid_at"],
    "shipping":    ["PK shipping_id", "FK order_id", "carrier", "status", "delivered_at"],
    "reviews":     ["PK review_id", "FK product_id", "FK customer_id", "FK order_id", "rating"],
    "returns":     ["PK return_id", "FK order_id", "FK item_id", "reason", "status", "refund_amount"],
}

# (table, x, y) positions on canvas
POSITIONS = {
    "categories":  (0.08, 0.72),
    "sellers":     (0.08, 0.38),
    "customers":   (0.38, 0.82),
    "products":    (0.38, 0.50),
    "orders":      (0.65, 0.72),
    "order_items": (0.65, 0.38),
    "payments":    (0.88, 0.72),
    "shipping":    (0.88, 0.50),
    "reviews":     (0.88, 0.28),
    "returns":     (0.65, 0.10),
}

# (from_table, to_table, label)
RELATIONSHIPS = [
    ("categories", "products",    "1:N"),
    ("sellers",    "products",    "1:N"),
    ("customers",  "orders",      "1:N"),
    ("products",   "order_items", "1:N"),
    ("orders",     "order_items", "1:N"),
    ("orders",     "payments",    "1:1"),
    ("orders",     "shipping",    "1:1"),
    ("products",   "reviews",     "1:N"),
    ("customers",  "reviews",     "1:N"),
    ("orders",     "returns",     "1:N"),
    ("order_items","returns",     "1:N"),
]

COLORS = {
    "header": "#2C3E50",
    "pk":     "#E8F4FD",
    "fk":     "#FEF9E7",
    "normal": "#FDFEFE",
    "border": "#2980B9",
    "arrow":  "#7F8C8D",
    "bg":     "#F8F9FA",
}

BOX_W, ROW_H, HEADER_H = 0.18, 0.028, 0.038


def draw_table(ax, name, fields, x, y):
    n = len(fields)
    total_h = HEADER_H + n * ROW_H + 0.01

    # Shadow
    shadow = FancyBboxPatch((x + 0.003, y - total_h - 0.003), BOX_W, total_h,
                             boxstyle="round,pad=0.005", linewidth=0,
                             facecolor="#BDC3C7", alpha=0.4, zorder=1)
    ax.add_patch(shadow)

    # Header
    header = FancyBboxPatch((x, y - HEADER_H), BOX_W, HEADER_H,
                             boxstyle="round,pad=0.003", linewidth=1.5,
                             edgecolor=COLORS["border"], facecolor=COLORS["header"], zorder=2)
    ax.add_patch(header)
    ax.text(x + BOX_W / 2, y - HEADER_H / 2, name.upper(),
            ha="center", va="center", fontsize=7.5, fontweight="bold",
            color="white", zorder=3)

    # Fields
    for i, field in enumerate(fields):
        fy = y - HEADER_H - (i + 1) * ROW_H
        is_pk = field.startswith("PK")
        is_fk = field.startswith("FK")
        color = COLORS["pk"] if is_pk else (COLORS["fk"] if is_fk else COLORS["normal"])
        rect = FancyBboxPatch((x, fy), BOX_W, ROW_H,
                               boxstyle="square,pad=0", linewidth=0.5,
                               edgecolor="#BDC3C7", facecolor=color, zorder=2)
        ax.add_patch(rect)
        prefix = "[PK] " if is_pk else ("[FK] " if is_fk else "  ")
        ax.text(x + 0.008, fy + ROW_H / 2, prefix + field.replace("PK ", "").replace("FK ", ""),
                va="center", fontsize=6, color="#2C3E50", zorder=3)

    # Outer border
    border = FancyBboxPatch((x, y - total_h), BOX_W, total_h,
                             boxstyle="round,pad=0.003", linewidth=1.5,
                             edgecolor=COLORS["border"], facecolor="none", zorder=4)
    ax.add_patch(border)

    # Return center-bottom and center-right for arrows
    return {
        "center": (x + BOX_W / 2, y - total_h / 2),
        "right":  (x + BOX_W, y - total_h / 2),
        "left":   (x, y - total_h / 2),
        "bottom": (x + BOX_W / 2, y - total_h),
        "top":    (x + BOX_W / 2, y),
    }


def draw_arrow(ax, p1, p2, label):
    ax.annotate("", xy=p2, xytext=p1,
                arrowprops=dict(arrowstyle="-|>", color=COLORS["arrow"],
                                lw=1.2, connectionstyle="arc3,rad=0.1"),
                zorder=0)
    mx, my = (p1[0] + p2[0]) / 2, (p1[1] + p2[1]) / 2
    ax.text(mx, my, label, fontsize=5.5, color="#E74C3C",
            ha="center", va="center",
            bbox=dict(boxstyle="round,pad=0.1", facecolor="white", edgecolor="none", alpha=0.8))


def main():
    fig, ax = plt.subplots(figsize=(22, 14))
    fig.patch.set_facecolor(COLORS["bg"])
    ax.set_facecolor(COLORS["bg"])
    ax.set_xlim(0, 1.1)
    ax.set_ylim(0, 1.0)
    ax.axis("off")

    # Title
    ax.text(0.55, 0.97, "E-Commerce Analytics Platform — Entity Relationship Diagram",
            ha="center", va="top", fontsize=14, fontweight="bold", color=COLORS["header"])
    ax.text(0.55, 0.94, "PostgreSQL · 10 Tables · Normalized to 3NF",
            ha="center", va="top", fontsize=9, color="#7F8C8D")

    # Draw tables and collect anchor points
    anchors = {}
    for name, fields in TABLES.items():
        x, y = POSITIONS[name]
        anchors[name] = draw_table(ax, name, fields, x, y)

    # Draw relationships
    for src, dst, label in RELATIONSHIPS:
        p1 = anchors[src]["center"]
        p2 = anchors[dst]["center"]
        draw_arrow(ax, p1, p2, label)

    # Legend
    legend_items = [
        mpatches.Patch(facecolor=COLORS["pk"],     edgecolor="#BDC3C7", label="Primary Key"),
        mpatches.Patch(facecolor=COLORS["fk"],     edgecolor="#BDC3C7", label="Foreign Key"),
        mpatches.Patch(facecolor=COLORS["normal"], edgecolor="#BDC3C7", label="Attribute"),
    ]
    ax.legend(handles=legend_items, loc="lower left", fontsize=8,
              framealpha=0.9, edgecolor="#BDC3C7")

    plt.tight_layout()
    out = "ERD.png"
    plt.savefig(out, dpi=180, bbox_inches="tight", facecolor=COLORS["bg"])
    print(f"✅ ERD saved to {out}")
    plt.close()


if __name__ == "__main__":
    main()
