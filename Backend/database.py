from contextlib import contextmanager
from datetime import datetime, timezone
import hashlib
import hmac
import secrets
import sqlite3
from pathlib import Path
from typing import Iterator

DB_PATH = Path(__file__).resolve().parent / "products.db"
UPLOAD_DIRECTORY = Path(__file__).parent / "uploads"
UPLOAD_DIRECTORY.mkdir(parents=True, exist_ok=True)

DEFAULT_CATEGORIES = [
    "Pottery",
    "Textiles",
    "Woodwork",
    "Jewellery",
    "Home Decor",
    "Baskets",
    "Art",
    "Food & Craft",
    "Handcrafted",
    "Other",
]

VALID_ORDER_STATUSES = [
    "pending",
    "confirmed",
    "shipped",
    "delivered",
    "cancelled",
]

DEMO_USER_EMAIL = "artisan@kalagiri.local"
DEMO_USER_PASSWORD = "artisan123"
DEMO_USER_NAME = "Artisan Studio"
DEMO_USER_PHONE = "+91 98765 43210"

SEED_PRODUCT = {
    "name": "Handmade Bamboo Basket",
    "material": "Bamboo",
    "category": "Baskets",
    "price_paise": 35000,
    "quantity": 5,
    "description": "A handwoven bamboo basket made for daily artisan use.",
    "artisan": DEMO_USER_NAME,
    "published": 1,
}

PRODUCT_SELECT_SQL = """
    SELECT id, name, material, category, price_paise, quantity, photo_path,
           description, artisan, published, seller_id, created_at, updated_at
    FROM products
"""


def utc_now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


def hash_password(password: str, salt: str | None = None) -> str:
    salt_hex = salt or secrets.token_hex(16)
    derived = hashlib.pbkdf2_hmac(
        "sha256",
        password.encode("utf-8"),
        salt_hex.encode("utf-8"),
        100_000,
    ).hex()
    return f"{salt_hex}${derived}"


def verify_password(password: str, stored_hash: str) -> bool:
    if "$" not in stored_hash:
        return False
    salt_hex, _ = stored_hash.split("$", 1)
    expected = hash_password(password, salt=salt_hex)
    return hmac.compare_digest(expected, stored_hash)


@contextmanager
def get_connection() -> Iterator[sqlite3.Connection]:
    connection = sqlite3.connect(DB_PATH)
    connection.row_factory = sqlite3.Row
    connection.execute("PRAGMA foreign_keys = ON")
    try:
        yield connection
        connection.commit()
    except Exception:
        connection.rollback()
        raise
    finally:
        connection.close()


def init_db() -> None:
    now = utc_now_iso()
    with get_connection() as connection:
        connection.execute(
            """
            CREATE TABLE IF NOT EXISTS users (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                name TEXT NOT NULL,
                email TEXT NOT NULL UNIQUE,
                phone TEXT NOT NULL DEFAULT '',
                password_hash TEXT NOT NULL,
                created_at TEXT NOT NULL
            )
            """
        )

        connection.execute(
            """
            CREATE TABLE IF NOT EXISTS sessions (
                token TEXT PRIMARY KEY,
                user_id INTEGER NOT NULL,
                created_at TEXT NOT NULL,
                FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
            )
            """
        )

        connection.execute(
            """
            CREATE TABLE IF NOT EXISTS products (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                name TEXT NOT NULL,
                material TEXT NOT NULL,
                category TEXT NOT NULL DEFAULT 'Handcrafted',
                price_paise INTEGER NOT NULL,
                quantity INTEGER NOT NULL,
                photo_path TEXT,
                description TEXT NOT NULL DEFAULT '',
                artisan TEXT NOT NULL DEFAULT 'Artisan Studio',
                published INTEGER NOT NULL DEFAULT 0,
                seller_id INTEGER,
                created_at TEXT NOT NULL DEFAULT '',
                updated_at TEXT NOT NULL DEFAULT '',
                FOREIGN KEY (seller_id) REFERENCES users (id) ON DELETE SET NULL
            )
            """
        )

        columns = [row[1] for row in connection.execute("PRAGMA table_info(products)")]
        if "photo_path" not in columns:
            connection.execute("ALTER TABLE products ADD COLUMN photo_path TEXT")
        if "description" not in columns:
            connection.execute(
                "ALTER TABLE products ADD COLUMN description TEXT NOT NULL DEFAULT ''"
            )
        if "artisan" not in columns:
            connection.execute(
                "ALTER TABLE products ADD COLUMN artisan TEXT NOT NULL DEFAULT 'Artisan Studio'"
            )
        if "published" not in columns:
            connection.execute(
                "ALTER TABLE products ADD COLUMN published INTEGER NOT NULL DEFAULT 0"
            )
        if "category" not in columns:
            connection.execute(
                "ALTER TABLE products ADD COLUMN category TEXT NOT NULL DEFAULT 'Handcrafted'"
            )
        if "seller_id" not in columns:
            connection.execute("ALTER TABLE products ADD COLUMN seller_id INTEGER")
        if "created_at" not in columns:
            connection.execute(
                "ALTER TABLE products ADD COLUMN created_at TEXT NOT NULL DEFAULT ''"
            )
        if "updated_at" not in columns:
            connection.execute(
                "ALTER TABLE products ADD COLUMN updated_at TEXT NOT NULL DEFAULT ''"
            )

        connection.execute(
            """
            CREATE TABLE IF NOT EXISTS favourites (
                user_id INTEGER NOT NULL,
                product_id INTEGER NOT NULL,
                created_at TEXT NOT NULL,
                PRIMARY KEY (user_id, product_id),
                FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
                FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE CASCADE
            )
            """
        )

        connection.execute(
            """
            CREATE TABLE IF NOT EXISTS orders (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                buyer_id INTEGER,
                seller_id INTEGER,
                buyer_name TEXT NOT NULL,
                buyer_phone TEXT NOT NULL DEFAULT '',
                fulfilment_type TEXT NOT NULL DEFAULT 'delivery',
                delivery_address TEXT NOT NULL DEFAULT '',
                payment_method TEXT NOT NULL DEFAULT 'cash_on_delivery',
                payment_status TEXT NOT NULL DEFAULT 'pending',
                status TEXT NOT NULL DEFAULT 'pending',
                total_paise INTEGER NOT NULL,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                FOREIGN KEY (buyer_id) REFERENCES users (id) ON DELETE SET NULL,
                FOREIGN KEY (seller_id) REFERENCES users (id) ON DELETE SET NULL
            )
            """
        )

        connection.execute(
            """
            CREATE TABLE IF NOT EXISTS order_items (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                order_id INTEGER NOT NULL,
                product_id INTEGER,
                product_name TEXT NOT NULL,
                photo_path TEXT,
                unit_price_paise INTEGER NOT NULL,
                quantity INTEGER NOT NULL,
                FOREIGN KEY (order_id) REFERENCES orders (id) ON DELETE CASCADE,
                FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE SET NULL
            )
            """
        )

        # Ensure a default demo artisan account exists for legacy data & quick demos
        demo_user = connection.execute(
            "SELECT id FROM users WHERE email = ?",
            (DEMO_USER_EMAIL,),
        ).fetchone()
        if demo_user is None:
            cursor = connection.execute(
                """
                INSERT INTO users (name, email, phone, password_hash, created_at)
                VALUES (?, ?, ?, ?, ?)
                """,
                (
                    DEMO_USER_NAME,
                    DEMO_USER_EMAIL,
                    DEMO_USER_PHONE,
                    hash_password(DEMO_USER_PASSWORD),
                    now,
                ),
            )
            demo_user_id = cursor.lastrowid
        else:
            demo_user_id = demo_user["id"]

        # Backfill legacy products missing seller_id or timestamps
        connection.execute(
            """
            UPDATE products
            SET seller_id = COALESCE(seller_id, ?),
                category = CASE WHEN TRIM(category) = '' THEN 'Handcrafted' ELSE category END,
                created_at = CASE WHEN created_at = '' THEN ? ELSE created_at END,
                updated_at = CASE WHEN updated_at = '' THEN ? ELSE updated_at END
            """,
            (demo_user_id, now, now),
        )

        existing = connection.execute(
            "SELECT COUNT(*) AS count FROM products"
        ).fetchone()
        if existing["count"] == 0:
            connection.execute(
                """
                INSERT INTO products (
                    name, material, category, price_paise, quantity, photo_path,
                    description, artisan, published, seller_id, created_at, updated_at
                )
                VALUES (:name, :material, :category, :price_paise, :quantity, NULL,
                        :description, :artisan, :published, :seller_id, :created_at, :updated_at)
                """,
                {
                    **SEED_PRODUCT,
                    "seller_id": demo_user_id,
                    "created_at": now,
                    "updated_at": now,
                },
            )


# ---------------------------------------------------------------------------
# Users & Sessions
# ---------------------------------------------------------------------------

def _public_user(row: sqlite3.Row) -> dict:
    return {
        "id": row["id"],
        "name": row["name"],
        "email": row["email"],
        "phone": row["phone"],
        "created_at": row["created_at"],
    }


def create_user(name: str, email: str, password: str, phone: str = "") -> dict | None:
    normalized_email = email.strip().lower()
    now = utc_now_iso()
    with get_connection() as connection:
        existing = connection.execute(
            "SELECT id FROM users WHERE email = ?",
            (normalized_email,),
        ).fetchone()
        if existing is not None:
            return None
        cursor = connection.execute(
            """
            INSERT INTO users (name, email, phone, password_hash, created_at)
            VALUES (?, ?, ?, ?, ?)
            """,
            (name.strip(), normalized_email, phone.strip(), hash_password(password), now),
        )
        row = connection.execute(
            "SELECT id, name, email, phone, created_at FROM users WHERE id = ?",
            (cursor.lastrowid,),
        ).fetchone()
        return _public_user(row)


def authenticate_user(email: str, password: str) -> dict | None:
    normalized_email = email.strip().lower()
    with get_connection() as connection:
        row = connection.execute(
            "SELECT id, name, email, phone, password_hash, created_at FROM users WHERE email = ?",
            (normalized_email,),
        ).fetchone()
        if row is None or not verify_password(password, row["password_hash"]):
            return None
        return _public_user(row)


def create_session(user_id: int) -> str:
    token = secrets.token_urlsafe(32)
    with get_connection() as connection:
        connection.execute(
            "INSERT INTO sessions (token, user_id, created_at) VALUES (?, ?, ?)",
            (token, user_id, utc_now_iso()),
        )
    return token


def get_user_by_token(token: str) -> dict | None:
    with get_connection() as connection:
        row = connection.execute(
            """
            SELECT u.id, u.name, u.email, u.phone, u.created_at
            FROM sessions s
            JOIN users u ON u.id = s.user_id
            WHERE s.token = ?
            """,
            (token,),
        ).fetchone()
        return _public_user(row) if row is not None else None


def delete_session(token: str) -> None:
    with get_connection() as connection:
        connection.execute("DELETE FROM sessions WHERE token = ?", (token,))


def get_default_seller_id() -> int | None:
    with get_connection() as connection:
        row = connection.execute(
            "SELECT id FROM users WHERE email = ?",
            (DEMO_USER_EMAIL,),
        ).fetchone()
        return int(row["id"]) if row is not None else None


# ---------------------------------------------------------------------------
# Products
# ---------------------------------------------------------------------------

def list_products(seller_id: int | None = None) -> list[dict]:
    with get_connection() as connection:
        if seller_id is not None:
            rows = connection.execute(
                f"{PRODUCT_SELECT_SQL} WHERE seller_id = ? ORDER BY id DESC",
                (seller_id,),
            ).fetchall()
        else:
            rows = connection.execute(
                f"{PRODUCT_SELECT_SQL} ORDER BY id DESC"
            ).fetchall()
        return [dict(row) for row in rows]


def list_published_products(
    query: str | None = None,
    category: str | None = None,
) -> list[dict]:
    clauses = ["published = 1"]
    params: list[object] = []

    if category and category.strip() and category.strip().lower() != "all":
        clauses.append("LOWER(category) = LOWER(?)")
        params.append(category.strip())

    if query and query.strip():
        like = f"%{query.strip().lower()}%"
        clauses.append(
            "(LOWER(name) LIKE ? OR LOWER(material) LIKE ? OR LOWER(category) LIKE ? "
            "OR LOWER(artisan) LIKE ? OR LOWER(description) LIKE ?)"
        )
        params.extend([like, like, like, like, like])

    where_sql = " AND ".join(clauses)
    with get_connection() as connection:
        rows = connection.execute(
            f"{PRODUCT_SELECT_SQL} WHERE {where_sql} ORDER BY id DESC",
            params,
        ).fetchall()
        return [dict(row) for row in rows]


def get_product(product_id: int) -> dict | None:
    with get_connection() as connection:
        row = connection.execute(
            f"{PRODUCT_SELECT_SQL} WHERE id = ?",
            (product_id,),
        ).fetchone()
        return dict(row) if row is not None else None


def insert_product(product: dict) -> dict:
    now = utc_now_iso()
    payload = {
        "name": product["name"],
        "material": product["material"],
        "category": product.get("category") or "Handcrafted",
        "price_paise": product["price_paise"],
        "quantity": product["quantity"],
        "photo_path": product.get("photo_path"),
        "description": product.get("description", ""),
        "artisan": product.get("artisan", "Artisan Studio"),
        "published": product.get("published", 0),
        "seller_id": product.get("seller_id") or get_default_seller_id(),
        "created_at": now,
        "updated_at": now,
    }
    with get_connection() as connection:
        cursor = connection.execute(
            """
            INSERT INTO products (
                name, material, category, price_paise, quantity, photo_path,
                description, artisan, published, seller_id, created_at, updated_at
            )
            VALUES (:name, :material, :category, :price_paise, :quantity, :photo_path,
                    :description, :artisan, :published, :seller_id, :created_at, :updated_at)
            """,
            payload,
        )
        row = connection.execute(
            f"{PRODUCT_SELECT_SQL} WHERE id = ?",
            (cursor.lastrowid,),
        ).fetchone()
        return dict(row)


def update_product(product_id: int, product: dict) -> dict | None:
    now = utc_now_iso()
    with get_connection() as connection:
        cursor = connection.execute(
            """
            UPDATE products
            SET name = :name,
                material = :material,
                category = COALESCE(:category, category),
                price_paise = :price_paise,
                quantity = :quantity,
                photo_path = COALESCE(:photo_path, photo_path),
                description = :description,
                artisan = :artisan,
                published = COALESCE(:published, published),
                updated_at = :updated_at
            WHERE id = :id
            """,
            {**product, "id": product_id, "updated_at": now},
        )
        if cursor.rowcount == 0:
            return None
        row = connection.execute(
            f"{PRODUCT_SELECT_SQL} WHERE id = ?",
            (product_id,),
        ).fetchone()
        return dict(row) if row is not None else None


def delete_product(product_id: int) -> dict | None:
    with get_connection() as connection:
        row = connection.execute(
            f"{PRODUCT_SELECT_SQL} WHERE id = ?",
            (product_id,),
        ).fetchone()
        if row is None:
            return None
        connection.execute("DELETE FROM products WHERE id = ?", (product_id,))
        return dict(row)


def set_product_photo(product_id: int, photo_path: str | None) -> dict | None:
    with get_connection() as connection:
        cursor = connection.execute(
            """
            UPDATE products
            SET photo_path = ?, updated_at = ?
            WHERE id = ?
            """,
            (photo_path, utc_now_iso(), product_id),
        )
        if cursor.rowcount == 0:
            return None
        row = connection.execute(
            f"{PRODUCT_SELECT_SQL} WHERE id = ?",
            (product_id,),
        ).fetchone()
        return dict(row) if row is not None else None


def set_product_published(product_id: int, published: int) -> dict | None:
    with get_connection() as connection:
        cursor = connection.execute(
            """
            UPDATE products
            SET published = ?, updated_at = ?
            WHERE id = ?
            """,
            (published, utc_now_iso(), product_id),
        )
        if cursor.rowcount == 0:
            return None
        row = connection.execute(
            f"{PRODUCT_SELECT_SQL} WHERE id = ?",
            (product_id,),
        ).fetchone()
        return dict(row) if row is not None else None


def publish_product(product_id: int) -> dict | None:
    return set_product_published(product_id, 1)


def unpublish_product(product_id: int) -> dict | None:
    return set_product_published(product_id, 0)


# ---------------------------------------------------------------------------
# Favourites
# ---------------------------------------------------------------------------

def list_favourite_ids(user_id: int) -> list[int]:
    with get_connection() as connection:
        rows = connection.execute(
            "SELECT product_id FROM favourites WHERE user_id = ? ORDER BY created_at DESC",
            (user_id,),
        ).fetchall()
        return [int(row["product_id"]) for row in rows]


def list_favourite_products(user_id: int) -> list[dict]:
    with get_connection() as connection:
        rows = connection.execute(
            """
            SELECT p.id, p.name, p.material, p.category, p.price_paise, p.quantity,
                   p.photo_path, p.description, p.artisan, p.published, p.seller_id,
                   p.created_at, p.updated_at
            FROM favourites f
            JOIN products p ON p.id = f.product_id
            WHERE f.user_id = ? AND p.published = 1
            ORDER BY f.created_at DESC
            """,
            (user_id,),
        ).fetchall()
        return [dict(row) for row in rows]


def add_favourite(user_id: int, product_id: int) -> bool:
    with get_connection() as connection:
        product = connection.execute(
            "SELECT id FROM products WHERE id = ?",
            (product_id,),
        ).fetchone()
        if product is None:
            return False
        connection.execute(
            """
            INSERT OR IGNORE INTO favourites (user_id, product_id, created_at)
            VALUES (?, ?, ?)
            """,
            (user_id, product_id, utc_now_iso()),
        )
        return True


def remove_favourite(user_id: int, product_id: int) -> None:
    with get_connection() as connection:
        connection.execute(
            "DELETE FROM favourites WHERE user_id = ? AND product_id = ?",
            (user_id, product_id),
        )


# ---------------------------------------------------------------------------
# Orders
# ---------------------------------------------------------------------------

def _hydrate_order(connection: sqlite3.Connection, row: sqlite3.Row) -> dict:
    order = dict(row)
    items = connection.execute(
        """
        SELECT id, order_id, product_id, product_name, photo_path,
               unit_price_paise, quantity
        FROM order_items
        WHERE order_id = ?
        ORDER BY id
        """,
        (order["id"],),
    ).fetchall()
    order["items"] = [dict(item) for item in items]
    return order


def create_orders_from_items(
    *,
    buyer_id: int | None,
    buyer_name: str,
    buyer_phone: str,
    fulfilment_type: str,
    delivery_address: str,
    payment_method: str,
    items: list[dict],
) -> list[dict]:
    """
    Create one order per seller so each artisan manages their own fulfilment.
    Atomically validates availability and decrements stock inside a single transaction.
    """
    if not items:
        raise ValueError("Order must contain at least one item")

    now = utc_now_iso()
    with get_connection() as connection:
        # Aggregate requested quantities per product_id to prevent double-spend in one payload
        requested_by_product: dict[int, int] = {}
        for item in items:
            pid = int(item["product_id"])
            qty = int(item["quantity"])
            if qty <= 0:
                raise ValueError("Quantity must be at least 1")
            requested_by_product[pid] = requested_by_product.get(pid, 0) + qty

        grouped_by_seller: dict[int | None, list[dict]] = {}
        for pid, qty in requested_by_product.items():
            product = connection.execute(
                f"{PRODUCT_SELECT_SQL} WHERE id = ?",
                (pid,),
            ).fetchone()
            if product is None or product["published"] != 1:
                raise LookupError(f"Product {pid} is not available for purchase")
            if product["quantity"] < qty:
                raise ValueError(
                    f"Only {product['quantity']} left in stock for '{product['name']}'"
                )

            connection.execute(
                "UPDATE products SET quantity = quantity - ?, updated_at = ? WHERE id = ?",
                (qty, now, pid),
            )
            seller_id = product["seller_id"]
            grouped_by_seller.setdefault(seller_id, []).append(
                {
                    "product_id": pid,
                    "product_name": product["name"],
                    "photo_path": product["photo_path"],
                    "unit_price_paise": int(product["price_paise"]),
                    "quantity": qty,
                }
            )

        created_orders: list[dict] = []
        for seller_id, seller_items in grouped_by_seller.items():
            total_paise = sum(
                entry["unit_price_paise"] * entry["quantity"]
                for entry in seller_items
            )
            cursor = connection.execute(
                """
                INSERT INTO orders (
                    buyer_id, seller_id, buyer_name, buyer_phone,
                    fulfilment_type, delivery_address, payment_method,
                    payment_status, status, total_paise, created_at, updated_at
                )
                VALUES (?, ?, ?, ?, ?, ?, ?, 'pending', 'pending', ?, ?, ?)
                """,
                (
                    buyer_id,
                    seller_id,
                    buyer_name.strip(),
                    buyer_phone.strip(),
                    fulfilment_type,
                    delivery_address.strip(),
                    payment_method,
                    total_paise,
                    now,
                    now,
                ),
            )
            order_id = cursor.lastrowid
            for entry in seller_items:
                connection.execute(
                    """
                    INSERT INTO order_items (
                        order_id, product_id, product_name, photo_path,
                        unit_price_paise, quantity
                    )
                    VALUES (?, ?, ?, ?, ?, ?)
                    """,
                    (
                        order_id,
                        entry["product_id"],
                        entry["product_name"],
                        entry["photo_path"],
                        entry["unit_price_paise"],
                        entry["quantity"],
                    ),
                )
            row = connection.execute(
                "SELECT * FROM orders WHERE id = ?",
                (order_id,),
            ).fetchone()
            created_orders.append(_hydrate_order(connection, row))

        return created_orders


def list_buyer_orders(buyer_id: int) -> list[dict]:
    with get_connection() as connection:
        rows = connection.execute(
            "SELECT * FROM orders WHERE buyer_id = ? ORDER BY id DESC",
            (buyer_id,),
        ).fetchall()
        return [_hydrate_order(connection, row) for row in rows]


def list_seller_orders(seller_id: int) -> list[dict]:
    with get_connection() as connection:
        rows = connection.execute(
            "SELECT * FROM orders WHERE seller_id = ? ORDER BY id DESC",
            (seller_id,),
        ).fetchall()
        return [_hydrate_order(connection, row) for row in rows]


def get_order(order_id: int) -> dict | None:
    with get_connection() as connection:
        row = connection.execute(
            "SELECT * FROM orders WHERE id = ?",
            (order_id,),
        ).fetchone()
        return _hydrate_order(connection, row) if row is not None else None


def update_order_status(order_id: int, new_status: str) -> dict | None:
    if new_status not in VALID_ORDER_STATUSES:
        raise ValueError(f"Invalid order status: {new_status}")

    now = utc_now_iso()
    with get_connection() as connection:
        row = connection.execute(
            "SELECT * FROM orders WHERE id = ?",
            (order_id,),
        ).fetchone()
        if row is None:
            return None

        old_status = row["status"]
        if old_status == "cancelled" and new_status != "cancelled":
            raise ValueError("Cannot update a cancelled order")

        # Restore product stock if transitioning into cancelled
        if old_status != "cancelled" and new_status == "cancelled":
            items = connection.execute(
                "SELECT product_id, quantity FROM order_items WHERE order_id = ?",
                (order_id,),
            ).fetchall()
            for item in items:
                if item["product_id"] is not None:
                    connection.execute(
                        "UPDATE products SET quantity = quantity + ?, updated_at = ? WHERE id = ?",
                        (item["quantity"], now, item["product_id"]),
                    )

        payment_status = row["payment_status"]
        if new_status == "delivered":
            payment_status = "paid"

        connection.execute(
            """
            UPDATE orders
            SET status = ?, payment_status = ?, updated_at = ?
            WHERE id = ?
            """,
            (new_status, payment_status, now, order_id),
        )
        updated = connection.execute(
            "SELECT * FROM orders WHERE id = ?",
            (order_id,),
        ).fetchone()
        return _hydrate_order(connection, updated)
