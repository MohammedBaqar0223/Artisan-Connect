from contextlib import asynccontextmanager
from io import BytesIO
from pathlib import Path
from typing import Literal
from uuid import uuid4

from fastapi import Depends, FastAPI, File, Header, HTTPException, Query, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from PIL import Image, ImageOps, UnidentifiedImageError
from pydantic import BaseModel, Field, field_validator

import database
from database import (
    DEFAULT_CATEGORIES,
    UPLOAD_DIRECTORY,
    add_favourite,
    authenticate_user,
    create_orders_from_items,
    create_session,
    create_user,
    delete_product as remove_product,
    delete_session,
    get_order,
    get_product,
    get_user_by_token,
    init_db,
    insert_product,
    list_buyer_orders,
    list_favourite_ids,
    list_favourite_products,
    list_products,
    list_published_products,
    list_seller_orders,
    publish_product,
    remove_favourite,
    set_product_photo,
    unpublish_product,
    update_order_status,
    update_product as save_product_update,
)


@asynccontextmanager
async def lifespan(_app: FastAPI):
    init_db()
    yield


app = FastAPI(title="KalaGiri Artisan Marketplace API", lifespan=lifespan)
app.add_middleware(
    CORSMiddleware,
    allow_origin_regex=r"https?://(localhost|127\.0\.0\.1)(:\d+)?",
    allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
    allow_headers=["Content-Type", "Authorization", "ngrok-skip-browser-warning"],
)

app.mount("/uploads", StaticFiles(directory=UPLOAD_DIRECTORY), name="uploads")


# ---------------------------------------------------------------------------
# Auth Dependencies
# ---------------------------------------------------------------------------

def _extract_bearer_token(authorization: str | None) -> str | None:
    if not authorization:
        return None
    parts = authorization.strip().split(" ", 1)
    if len(parts) == 2 and parts[0].lower() == "bearer" and parts[1].strip():
        return parts[1].strip()
    return None


def get_optional_user(
    authorization: str | None = Header(default=None),
) -> dict | None:
    token = _extract_bearer_token(authorization)
    if not token:
        return None
    return get_user_by_token(token)


def require_user(
    authorization: str | None = Header(default=None),
) -> dict:
    token = _extract_bearer_token(authorization)
    if not token:
        raise HTTPException(status_code=401, detail="Sign in required")
    user = get_user_by_token(token)
    if user is None:
        raise HTTPException(status_code=401, detail="Session expired or invalid")
    return user


def _assert_seller_access(product: dict, user: dict | None) -> None:
    if user is None:
        return
    owner_id = product.get("seller_id")
    if owner_id is not None and owner_id != user["id"]:
        raise HTTPException(
            status_code=403,
            detail="You can only modify your own listings",
        )


# ---------------------------------------------------------------------------
# Pydantic Schemas
# ---------------------------------------------------------------------------

class RegisterInput(BaseModel):
    name: str = Field(min_length=2, max_length=100)
    email: str = Field(min_length=5, max_length=160)
    password: str = Field(min_length=6, max_length=128)
    phone: str = Field(default="", max_length=30)

    @field_validator("name", "email", "phone", mode="before")
    @classmethod
    def strip_text(cls, value: object) -> object:
        return value.strip() if isinstance(value, str) else value

    @field_validator("email")
    @classmethod
    def validate_email(cls, value: str) -> str:
        if "@" not in value or "." not in value.split("@")[-1]:
            raise ValueError("Enter a valid email address")
        return value.lower()


class LoginInput(BaseModel):
    email: str = Field(min_length=3, max_length=160)
    password: str = Field(min_length=1, max_length=128)

    @field_validator("email", mode="before")
    @classmethod
    def strip_email(cls, value: object) -> object:
        return value.strip().lower() if isinstance(value, str) else value


class _ProductBase(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    material: str = Field(min_length=1, max_length=100)
    category: str = Field(default="Handcrafted", min_length=1, max_length=60)
    price_paise: int = Field(ge=0)
    quantity: int = Field(ge=0)
    photo_path: str | None = None
    description: str = Field(default="")
    artisan: str = Field(default="")

    @field_validator("name", "material", mode="before")
    @classmethod
    def strip_required_text(cls, value: object) -> object:
        if isinstance(value, str):
            return value.strip()
        return value

    @field_validator("category", mode="before")
    @classmethod
    def normalize_category(cls, value: object) -> object:
        if value is None:
            return "Handcrafted"
        if isinstance(value, str):
            trimmed = value.strip()
            return trimmed if trimmed else "Handcrafted"
        return value

    @field_validator("description", mode="before")
    @classmethod
    def normalize_description(cls, value: object) -> object:
        if value is None:
            return ""
        if isinstance(value, str):
            return value.strip()
        return value

    @field_validator("artisan", mode="before")
    @classmethod
    def normalize_artisan(cls, value: object) -> object:
        if value is None:
            return ""
        if isinstance(value, str):
            return value.strip()
        return value


class ProductCreate(_ProductBase):
    published: int = Field(default=0, ge=0, le=1)


class ProductUpdate(_ProductBase):
    category: str | None = Field(default=None, min_length=1, max_length=60)
    published: int | None = Field(default=None, ge=0, le=1)


class OrderItemInput(BaseModel):
    product_id: int = Field(ge=1)
    quantity: int = Field(ge=1, le=1000)


class OrderCreateInput(BaseModel):
    items: list[OrderItemInput] = Field(min_length=1)
    buyer_name: str = Field(min_length=1, max_length=120)
    buyer_phone: str = Field(min_length=6, max_length=30)
    fulfilment_type: Literal["delivery", "pickup"] = "delivery"
    delivery_address: str = Field(default="", max_length=400)
    payment_method: Literal["cash_on_delivery", "upi_on_delivery", "pay_on_pickup"] = (
        "cash_on_delivery"
    )

    @field_validator("buyer_name", "buyer_phone", "delivery_address", mode="before")
    @classmethod
    def strip_order_fields(cls, value: object) -> object:
        return value.strip() if isinstance(value, str) else value


class OrderStatusUpdate(BaseModel):
    status: Literal["pending", "confirmed", "shipped", "delivered", "cancelled"]


class PricingInput(BaseModel):
    material_cost: float = Field(default=0, ge=0, le=10_000_000)
    labour_cost: float = Field(default=0, ge=0, le=10_000_000)
    packaging_cost: float = Field(default=0, ge=0, le=10_000_000)
    overhead_cost: float = Field(default=0, ge=0, le=10_000_000)
    name: str = Field(default="", max_length=120)
    category: str = Field(default="", max_length=60)
    material: str = Field(default="", max_length=100)
    description: str = Field(default="", max_length=500)
    hours_spent: float = Field(default=0, ge=0, le=500)


CATEGORY_MARGIN_PERCENT = {
    "pottery": 40,
    "textiles": 42,
    "woodwork": 45,
    "jewellery": 50,
    "home decor": 40,
    "baskets": 38,
    "art": 55,
    "food & craft": 35,
    "handcrafted": 35,
    "other": 35,
}

CATEGORY_BASE_BENCHMARK = {
    "pottery": 420.0,
    "textiles": 750.0,
    "woodwork": 680.0,
    "jewellery": 550.0,
    "home decor": 520.0,
    "baskets": 360.0,
    "art": 850.0,
    "food & craft": 280.0,
    "handcrafted": 400.0,
    "other": 380.0,
}

PREMIUM_KEYWORDS = {
    "handwoven",
    "hand-painted",
    "handpainted",
    "embroidered",
    "carved",
    "silk",
    "brass",
    "silver",
    "teak",
    "organic",
    "natural dye",
    "sculpture",
    "filigree",
    "terracotta",
}


# ---------------------------------------------------------------------------
# Health & Metadata
# ---------------------------------------------------------------------------

@app.get("/")
def home():
    return {"Message": "Hello", "app": "KalaGiri Artisan Marketplace"}


@app.get("/categories")
def get_categories():
    return DEFAULT_CATEGORIES


# ---------------------------------------------------------------------------
# Auth Endpoints
# ---------------------------------------------------------------------------

@app.post("/auth/register", status_code=201)
def register(payload: RegisterInput):
    user = create_user(
        name=payload.name,
        email=payload.email,
        password=payload.password,
        phone=payload.phone,
    )
    if user is None:
        raise HTTPException(
            status_code=409,
            detail="An account with this email already exists",
        )
    token = create_session(user["id"])
    return {"token": token, "user": user}


@app.post("/auth/login")
def login(payload: LoginInput):
    user = authenticate_user(payload.email, payload.password)
    if user is None:
        raise HTTPException(status_code=401, detail="Invalid email or password")
    token = create_session(user["id"])
    return {"token": token, "user": user}


@app.post("/auth/logout")
def logout(authorization: str | None = Header(default=None)):
    token = _extract_bearer_token(authorization)
    if token:
        delete_session(token)
    return {"ok": True}


@app.get("/auth/me")
def me(user: dict = Depends(require_user)):
    return user


# ---------------------------------------------------------------------------
# Products & Marketplace Catalog
# ---------------------------------------------------------------------------

@app.get("/products")
def get_products(
    mine: bool = Query(default=False),
    user: dict | None = Depends(get_optional_user),
):
    if mine:
        if user is None:
            raise HTTPException(status_code=401, detail="Sign in to view your listings")
        return list_products(seller_id=user["id"])
    return list_products()


@app.get("/catalog")
def get_published_products(
    q: str | None = Query(default=None),
    category: str | None = Query(default=None),
):
    return list_published_products(query=q, category=category)


@app.get("/products/{product_id}")
def get_product_by_id(product_id: int):
    product = get_product(product_id)
    if product is None:
        raise HTTPException(status_code=404, detail="Product not found")
    return product


@app.post("/products", status_code=201)
def add_product(
    product: ProductCreate,
    user: dict | None = Depends(get_optional_user),
):
    data = product.model_dump()
    if not data["artisan"]:
        data["artisan"] = user["name"] if user is not None else "Artisan Studio"
    if user is not None:
        data["seller_id"] = user["id"]
    return insert_product(data)


@app.put("/products/{product_id}")
def update_product(
    product_id: int,
    product: ProductUpdate,
    user: dict | None = Depends(get_optional_user),
):
    existing = get_product(product_id)
    if existing is None:
        raise HTTPException(status_code=404, detail="Product not found")
    _assert_seller_access(existing, user)

    data = product.model_dump()
    if not data["artisan"]:
        data["artisan"] = existing.get("artisan") or (
            user["name"] if user is not None else "Artisan Studio"
        )
    updated = save_product_update(product_id, data)
    if updated is None:
        raise HTTPException(status_code=404, detail="Product not found")
    return updated


@app.delete("/products/{product_id}")
def delete_product_route(
    product_id: int,
    user: dict | None = Depends(get_optional_user),
):
    existing = get_product(product_id)
    if existing is None:
        raise HTTPException(status_code=404, detail="Product not found")
    _assert_seller_access(existing, user)

    deleted = remove_product(product_id)
    if deleted is None:
        raise HTTPException(status_code=404, detail="Product not found")

    photo_path = deleted.get("photo_path")
    if photo_path:
        photo_file = database.UPLOAD_DIRECTORY / Path(photo_path).name
        if photo_file.exists():
            photo_file.unlink()

    return {"deleted": True, "id": product_id}


@app.post("/products/{product_id}/publish", status_code=200)
def publish_product_route(
    product_id: int,
    user: dict | None = Depends(get_optional_user),
):
    existing = get_product(product_id)
    if existing is None:
        raise HTTPException(status_code=404, detail="Product not found")
    _assert_seller_access(existing, user)

    product = publish_product(product_id)
    if product is None:
        raise HTTPException(status_code=404, detail="Product not found")
    return product


@app.post("/products/{product_id}/unpublish", status_code=200)
def unpublish_product_route(
    product_id: int,
    user: dict | None = Depends(get_optional_user),
):
    existing = get_product(product_id)
    if existing is None:
        raise HTTPException(status_code=404, detail="Product not found")
    _assert_seller_access(existing, user)

    product = unpublish_product(product_id)
    if product is None:
        raise HTTPException(status_code=404, detail="Product not found")
    return product


@app.post("/products/{product_id}/photo")
async def upload_product_photo(
    product_id: int,
    file: UploadFile = File(...),
    user: dict | None = Depends(get_optional_user),
):
    product = get_product(product_id)
    if product is None:
        raise HTTPException(status_code=404, detail="Product not found")
    _assert_seller_access(product, user)

    if not file.filename:
        raise HTTPException(status_code=400, detail="File name is required")

    contents = await file.read()
    if len(contents) > 8 * 1024 * 1024:
        raise HTTPException(status_code=413, detail="Photo is too large")

    try:
        image = Image.open(BytesIO(contents))
        image = ImageOps.exif_transpose(image)
        image = image.convert("RGB")
    except (UnidentifiedImageError, OSError):
        raise HTTPException(status_code=400, detail="Uploaded file is not a valid image")

    old_path = product.get("photo_path")

    file_id = str(uuid4())
    filename = f"{file_id}.jpg"
    destination = database.UPLOAD_DIRECTORY / filename
    image.save(destination, format="JPEG", quality=85)

    photo_path = f"/uploads/{filename}"
    updated = set_product_photo(product_id, photo_path)
    if updated is None:
        if destination.exists():
            destination.unlink()
        raise HTTPException(status_code=404, detail="Product not found")

    if old_path:
        old_file = database.UPLOAD_DIRECTORY / Path(old_path).name
        if old_file.exists() and old_file != destination:
            old_file.unlink()

    return {"photo_path": photo_path}


# ---------------------------------------------------------------------------
# Favourites
# ---------------------------------------------------------------------------

@app.get("/favourites")
def get_favourites(user: dict = Depends(require_user)):
    return {
        "ids": list_favourite_ids(user["id"]),
        "products": list_favourite_products(user["id"]),
    }


@app.post("/favourites/{product_id}", status_code=200)
def save_favourite(product_id: int, user: dict = Depends(require_user)):
    ok = add_favourite(user["id"], product_id)
    if not ok:
        raise HTTPException(status_code=404, detail="Product not found")
    return {"saved": True, "product_id": product_id}


@app.delete("/favourites/{product_id}", status_code=200)
def delete_favourite(product_id: int, user: dict = Depends(require_user)):
    remove_favourite(user["id"], product_id)
    return {"saved": False, "product_id": product_id}


# ---------------------------------------------------------------------------
# Orders
# ---------------------------------------------------------------------------

@app.post("/orders", status_code=201)
def place_order(
    payload: OrderCreateInput,
    user: dict = Depends(require_user),
):
    if payload.fulfilment_type == "delivery" and not payload.delivery_address:
        raise HTTPException(
            status_code=422,
            detail="Delivery address is required for delivery orders",
        )

    try:
        orders = create_orders_from_items(
            buyer_id=user["id"],
            buyer_name=payload.buyer_name,
            buyer_phone=payload.buyer_phone,
            fulfilment_type=payload.fulfilment_type,
            delivery_address=payload.delivery_address,
            payment_method=payload.payment_method,
            items=[item.model_dump() for item in payload.items],
        )
    except LookupError as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from exc
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc

    return {"orders": orders}


@app.get("/orders/buying")
def get_my_purchases(user: dict = Depends(require_user)):
    return list_buyer_orders(user["id"])


@app.get("/orders/selling")
def get_incoming_orders(user: dict = Depends(require_user)):
    return list_seller_orders(user["id"])


@app.patch("/orders/{order_id}/status")
def change_order_status(
    order_id: int,
    payload: OrderStatusUpdate,
    user: dict = Depends(require_user),
):
    order = get_order(order_id)
    if order is None:
        raise HTTPException(status_code=404, detail="Order not found")

    is_seller = order["seller_id"] == user["id"]
    is_buyer = order["buyer_id"] == user["id"]

    if not is_seller and not is_buyer:
        raise HTTPException(status_code=403, detail="You do not have access to this order")

    if not is_seller:
        if payload.status != "cancelled":
            raise HTTPException(
                status_code=403,
                detail="Only the seller can update order progress",
            )
        if order["status"] != "pending":
            raise HTTPException(
                status_code=400,
                detail="You can only cancel orders while they are still pending",
            )

    try:
        updated = update_order_status(order_id, payload.status)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc

    return updated


# ---------------------------------------------------------------------------
# AI-Assisted Pricing Endpoint
# ---------------------------------------------------------------------------

@app.post("/pricing/suggest")
def suggest_price(pricing: PricingInput):
    direct_cost = (
        pricing.material_cost
        + pricing.labour_cost
        + pricing.packaging_cost
        + pricing.overhead_cost
    )

    category_key = pricing.category.strip().lower()
    has_craft_context = bool(
        category_key or pricing.name.strip() or pricing.description.strip() or pricing.hours_spent > 0
    )

    if direct_cost > 0 and not has_craft_context:
        margin_percent = 35
        suggested_price = round(direct_cost * 1.35, 2)
        min_price = round(direct_cost * 1.20, 2)
        max_price = round(direct_cost * 1.50, 2)
        explanation = (
            f"Direct manufacturing and handling costs total ₹{direct_cost:.2f}. "
            f"Adding a fair {margin_percent}% artisan margin gives a suggested "
            f"starting price of ₹{suggested_price:.2f}."
        )
    else:
        margin_percent = CATEGORY_MARGIN_PERCENT.get(category_key, 35)
        combined_text = (
            f"{pricing.name} {pricing.material} {pricing.description}".lower()
        )
        matched_signals = [kw for kw in PREMIUM_KEYWORDS if kw in combined_text]
        craftsmanship_bonus = min(len(matched_signals) * 3, 12)
        effective_margin = margin_percent + craftsmanship_bonus

        if direct_cost > 0:
            time_allowance = pricing.hours_spent * 60.0 if pricing.labour_cost == 0 else 0.0
            effective_cost = direct_cost + time_allowance
            suggested_price = round(effective_cost * (1 + effective_margin / 100.0), 2)
            min_price = round(effective_cost * (1 + max(20, effective_margin - 12) / 100.0), 2)
            max_price = round(effective_cost * (1 + (effective_margin + 15) / 100.0), 2)
            detail_note = (
                f" Craft details ({', '.join(matched_signals[:3])}) added +{craftsmanship_bonus}% craftsmanship value."
                if matched_signals
                else ""
            )
            explanation = (
                f"Your base cost is ₹{effective_cost:.2f}. For "
                f"{pricing.category.strip() or 'handmade'} pieces, a {effective_margin}% "
                f"artisan margin suggests starting around ₹{suggested_price:.2f} "
                f"(fair range ₹{min_price:.0f}–₹{max_price:.0f}).{detail_note}"
            )
        else:
            benchmark = CATEGORY_BASE_BENCHMARK.get(category_key, 400.0)
            time_component = pricing.hours_spent * 120.0
            suggested_price = round(
                (benchmark + time_component) * (1 + craftsmanship_bonus / 100.0), 2
            )
            min_price = round(suggested_price * 0.85, 2)
            max_price = round(suggested_price * 1.20, 2)
            explanation = (
                f"Based on typical local craft pricing for "
                f"{pricing.category.strip() or 'handmade goods'}"
                f"{f' and {pricing.hours_spent:g} hrs of work' if pricing.hours_spent > 0 else ''}, "
                f"a reasonable starting price is ₹{suggested_price:.2f}. "
                f"Add your material and labour costs for a tighter estimate."
            )
            effective_margin = margin_percent + craftsmanship_bonus

        margin_percent = effective_margin

    return {
        "suggested_price": suggested_price,
        "price_range_min": min_price,
        "price_range_max": max_price,
        "explanation": explanation,
        "disclaimer": (
            "This is a starting suggestion only — not an appraisal or guaranteed "
            "sale price. You are always in control of your final price."
        ),
        "breakdown": {
            "materials": pricing.material_cost,
            "labour": pricing.labour_cost,
            "packaging": pricing.packaging_cost,
            "overhead": pricing.overhead_cost,
            "direct_cost": round(direct_cost, 2),
            "margin_percent": margin_percent,
        },
    }
