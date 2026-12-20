from io import BytesIO
from fastapi.staticfiles import StaticFiles
from fastapi.testclient import TestClient
from PIL import Image
import pytest

import database
import main


@pytest.fixture
def client(tmp_path, monkeypatch):
    db_path = tmp_path / "test_products.db"
    uploads_dir = tmp_path / "uploads"
    uploads_dir.mkdir(parents=True, exist_ok=True)

    monkeypatch.setattr(database, "DB_PATH", db_path)
    monkeypatch.setattr(database, "UPLOAD_DIRECTORY", uploads_dir)
    monkeypatch.setattr(main, "UPLOAD_DIRECTORY", uploads_dir)

    for route in main.app.routes:
        if getattr(route, "name", None) == "uploads":
            route.app = StaticFiles(directory=uploads_dir)

    with TestClient(main.app) as test_client:
        yield test_client


def sample_payload(**overrides):
    data = {
        "name": "Terracotta Vase",
        "material": "Clay",
        "category": "Pottery",
        "price_paise": 45000,
        "quantity": 6,
        "description": "Hand-painted clay vase",
        "artisan": "Kala Studio",
    }
    data.update(overrides)
    return data


def auth_headers(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}


def test_register_login_me_and_logout(client):
    reg = client.post(
        "/auth/register",
        json={
            "name": "Meera Craft",
            "email": "meera@example.com",
            "password": "password123",
            "phone": "+91 90000 11111",
        },
    )
    assert reg.status_code == 201
    token = reg.json()["token"]
    assert reg.json()["user"]["name"] == "Meera Craft"

    # Duplicate email returns 409
    dup = client.post(
        "/auth/register",
        json={
            "name": "Other",
            "email": "MEERA@example.com",
            "password": "password123",
        },
    )
    assert dup.status_code == 409

    me = client.get("/auth/me", headers=auth_headers(token))
    assert me.status_code == 200
    assert me.json()["email"] == "meera@example.com"

    logout = client.post("/auth/logout", headers=auth_headers(token))
    assert logout.status_code == 200
    assert client.get("/auth/me", headers=auth_headers(token)).status_code == 401

    login = client.post(
        "/auth/login",
        json={"email": "meera@example.com", "password": "password123"},
    )
    assert login.status_code == 200
    assert login.json()["user"]["name"] == "Meera Craft"


def test_create_publish_unpublish_edit_and_delete(client):
    reg = client.post(
        "/auth/register",
        json={
            "name": "Seller One",
            "email": "seller1@example.com",
            "password": "password123",
        },
    )
    headers = auth_headers(reg.json()["token"])

    created = client.post("/products", json=sample_payload(), headers=headers)
    assert created.status_code == 201
    product = created.json()
    product_id = product["id"]
    assert product["published"] == 0
    assert product["category"] == "Pottery"

    # Publish
    published = client.post(f"/products/{product_id}/publish", headers=headers)
    assert published.status_code == 200
    assert published.json()["published"] == 1

    # Filter catalog by category and search query
    by_cat = client.get("/catalog", params={"category": "Pottery", "q": "vase"})
    assert by_cat.status_code == 200
    assert any(p["id"] == product_id for p in by_cat.json())

    # Edit without sending 'published' must preserve published == 1
    updated = client.put(
        f"/products/{product_id}",
        json=sample_payload(quantity=3, name="Terracotta Vase v2"),
        headers=headers,
    )
    assert updated.status_code == 200
    assert updated.json()["name"] == "Terracotta Vase v2"
    assert updated.json()["quantity"] == 3
    assert updated.json()["published"] == 1

    # Another user cannot edit or delete Seller One's listing
    other = client.post(
        "/auth/register",
        json={
            "name": "Other User",
            "email": "other@example.com",
            "password": "password123",
        },
    )
    other_headers = auth_headers(other.json()["token"])
    assert (
        client.delete(f"/products/{product_id}", headers=other_headers).status_code
        == 403
    )

    # Unpublish removes from catalog
    unpub = client.post(f"/products/{product_id}/unpublish", headers=headers)
    assert unpub.status_code == 200
    assert unpub.json()["published"] == 0
    assert all(p["id"] != product_id for p in client.get("/catalog").json())

    # Delete removes listing cleanly
    deleted = client.delete(f"/products/{product_id}", headers=headers)
    assert deleted.status_code == 200
    assert client.get(f"/products/{product_id}").status_code == 404


def test_validation_rejects_blank_name_material_and_negative_values(client):
    assert client.post("/products", json=sample_payload(name="   ")).status_code == 422
    assert (
        client.post("/products", json=sample_payload(material="   ")).status_code == 422
    )
    assert client.post("/products", json=sample_payload(quantity=-1)).status_code == 422
    assert (
        client.post("/products", json=sample_payload(price_paise=-10)).status_code
        == 422
    )

    blank_artisan = client.post("/products", json=sample_payload(artisan="   "))
    assert blank_artisan.status_code == 201
    assert blank_artisan.json()["artisan"] == "Artisan Studio"


def test_photo_upload_validation_and_replacement(client):
    product_id = client.post("/products", json=sample_payload()).json()["id"]
    endpoint = f"/products/{product_id}/photo"

    assert (
        client.post(endpoint, files={"file": ("bad.jpg", b"not an image")}).status_code
        == 400
    )
    assert (
        client.post(
            endpoint, files={"file": ("big.jpg", b"x" * (8 * 1024 * 1024 + 1))}
        ).status_code
        == 413
    )

    buf = BytesIO()
    Image.new("RGB", (32, 32), "red").save(buf, "PNG")
    img_bytes = buf.getvalue()

    first = client.post(endpoint, files={"file": ("vase.png", img_bytes)})
    assert first.status_code == 200
    first_path = first.json()["photo_path"]
    assert client.get(first_path).status_code == 200
    assert client.get(first_path).headers["content-type"] == "image/jpeg"

    second = client.post(endpoint, files={"file": ("vase2.png", img_bytes)})
    assert second.status_code == 200
    second_path = second.json()["photo_path"]
    assert second_path != first_path
    assert client.get(first_path).status_code == 404
    assert client.get(second_path).status_code == 200
    assert client.get(f"/products/{product_id}").json()["photo_path"] == second_path


def test_favourites_and_full_order_lifecycle(client):
    seller_tok = client.post(
        "/auth/register",
        json={
            "name": "Artisan A",
            "email": "artisan_a@example.com",
            "password": "password123",
        },
    ).json()["token"]
    buyer_tok = client.post(
        "/auth/register",
        json={
            "name": "Buyer B",
            "email": "buyer_b@example.com",
            "password": "password123",
            "phone": "+91 99999 00000",
        },
    ).json()["token"]

    prod = client.post(
        "/products",
        json=sample_payload(quantity=5, published=1),
        headers=auth_headers(seller_tok),
    ).json()
    pid = prod["id"]

    # Favourites flow
    assert (
        client.post(f"/favourites/{pid}", headers=auth_headers(buyer_tok)).status_code
        == 200
    )
    favs = client.get("/favourites", headers=auth_headers(buyer_tok)).json()
    assert pid in favs["ids"]
    assert (
        client.delete(
            f"/favourites/{pid}", headers=auth_headers(buyer_tok)
        ).status_code
        == 200
    )
    assert pid not in client.get("/favourites", headers=auth_headers(buyer_tok)).json()["ids"]

    # Place order -> decrements stock from 5 to 3
    order_resp = client.post(
        "/orders",
        json={
            "items": [{"product_id": pid, "quantity": 2}],
            "buyer_name": "Buyer B",
            "buyer_phone": "+91 99999 00000",
            "fulfilment_type": "delivery",
            "delivery_address": "12 Craft Lane, Jaipur",
            "payment_method": "cash_on_delivery",
        },
        headers=auth_headers(buyer_tok),
    )
    assert order_resp.status_code == 201
    order = order_resp.json()["orders"][0]
    order_id = order["id"]
    assert order["total_paise"] == 90000
    assert order["status"] == "pending"
    assert client.get(f"/products/{pid}").json()["quantity"] == 3

    # Buyer sees purchase; seller sees incoming order
    assert len(client.get("/orders/buying", headers=auth_headers(buyer_tok)).json()) == 1
    assert len(client.get("/orders/selling", headers=auth_headers(seller_tok)).json()) == 1

    # Buyer cannot mark order shipped
    assert (
        client.patch(
            f"/orders/{order_id}/status",
            json={"status": "shipped"},
            headers=auth_headers(buyer_tok),
        ).status_code
        == 403
    )

    # Seller confirms -> ships -> delivers
    for next_status in ("confirmed", "shipped", "delivered"):
        upd = client.patch(
            f"/orders/{order_id}/status",
            json={"status": next_status},
            headers=auth_headers(seller_tok),
        )
        assert upd.status_code == 200
        assert upd.json()["status"] == next_status

    assert (
        client.get("/orders/buying", headers=auth_headers(buyer_tok)).json()[0][
            "payment_status"
        ]
        == "paid"
    )

    # Buyer cancels a second pending order -> restores stock
    order2 = client.post(
        "/orders",
        json={
            "items": [{"product_id": pid, "quantity": 2}],
            "buyer_name": "Buyer B",
            "buyer_phone": "+91 99999 00000",
            "fulfilment_type": "pickup",
            "payment_method": "pay_on_pickup",
        },
        headers=auth_headers(buyer_tok),
    ).json()["orders"][0]
    assert client.get(f"/products/{pid}").json()["quantity"] == 1

    cancelled = client.patch(
        f"/orders/{order2['id']}/status",
        json={"status": "cancelled"},
        headers=auth_headers(buyer_tok),
    )
    assert cancelled.status_code == 200
    assert cancelled.json()["status"] == "cancelled"
    assert client.get(f"/products/{pid}").json()["quantity"] == 3


def test_pricing_suggest_endpoint(client):
    # Direct cost-only mode (backwards compatible)
    resp = client.post(
        "/pricing/suggest",
        json={
            "material_cost": 100,
            "labour_cost": 80,
            "packaging_cost": 20,
            "overhead_cost": 30,
        },
    )
    assert resp.status_code == 200
    body = resp.json()
    assert body["suggested_price"] == 310.5
    assert body["breakdown"]["direct_cost"] == 230
    assert "disclaimer" in body
    assert body["price_range_min"] < body["suggested_price"] < body["price_range_max"]

    # Craft-context mode without explicit cost breakdown
    craft_resp = client.post(
        "/pricing/suggest",
        json={
            "name": "Handwoven Silk Scarf",
            "category": "Textiles",
            "material": "Silk",
            "hours_spent": 4,
        },
    )
    assert craft_resp.status_code == 200
    craft_body = craft_resp.json()
    assert craft_body["suggested_price"] > 0
    assert craft_body["price_range_min"] < craft_body["price_range_max"]
