# KalaGiri — Artisan Marketplace App

**KalaGiri** is a welcoming, accessible mobile marketplace built with **Flutter**, **FastAPI**, and **SQLite** that connects local artisans and everyday consumers—allowing anyone to discover, buy, and sell handmade crafts from a single unified account, backed by an AI-assisted craft pricing assistant.

---

## App Screenshots

| Home Marketplace | Product Details | Sign In / Register |
| :---: | :---: | :---: |
| <img src="docs/screenshots/home_marketplace.jpg" alt="Home Marketplace" width="240" /> | <img src="docs/screenshots/product_detail.jpg" alt="Product Details" width="240" /> | <img src="docs/screenshots/sign_in.png" alt="Sign In" width="240" /> |
| Browse all crafts with search, category chips, stock badges & favourites | Clear pricing, artisan info, availability, Add to Cart & Buy Now | One unified account for buying & selling with demo quick sign-in |

| My Market (Seller Area) | AI Pricing Assistant (Suggestion) | AI Pricing Assistant (Cost Breakdown) |
| :---: | :---: | :---: |
| <img src="docs/screenshots/my_market.jpg" alt="My Market" width="240" /> | <img src="docs/screenshots/pricing_assistant_summary.jpg" alt="AI Pricing Assistant Summary" width="240" /> | <img src="docs/screenshots/pricing_assistant_costs.png" alt="AI Pricing Assistant Costs" width="240" /> |
| Manage listings, Draft/Live status, Delete, and Incoming Orders | Backend-synced suggested price, fair range, and craft context | Direct cost breakdown, margin explanation, and one-tap price apply |

---

## Key Features

### Shared Home Marketplace (Buyer Experience)
- **Product Discovery Landing Page:** Opens directly into the shared catalog showing published crafts from all sellers across the platform.
- **Search & Category Filters:** Live search across product names, materials, categories, artisans, and descriptions, paired with horizontal category chips (`All`, `Saved`, `Pottery`, `Textiles`, `Woodwork`, `Jewellery`, `Home Decor`, `Baskets`, `Art`, `Food & Craft`, `Handcrafted`, `Other`).
- **Favourites:** Save and revisit favourite crafts with one tap (persisted per account in SQLite).
- **Rich Product Details:** Full-bleed photography, category & material info, live stock availability, artisan identity, and clear **Add to Cart** and **Buy Now** actions.
- **Cart, Checkout & Order Tracking:**
  - Cart with stock-aware quantity controls and live AppBar badge.
  - Checkout supporting **Delivery** or **Local Pickup**, with **Cash on Delivery**, **UPI on Delivery**, or **Pay on Pickup**.
  - Atomic stock validation and deduction on order placement, automatic stock restoration on cancellation, and buyer order history (**My Orders**).

### My Market (Seller Experience)
- **Unified Account:** No separate buyer/seller accounts—any signed-in user can tap **My Market** in the Home AppBar to list and manage their own crafts.
- **Listing Management:** Create, edit, preview, publish/unpublish (Draft ↔ Live), and delete product listings with camera or gallery photo uploads.
- **Listing Preview:** Preview how a product will look to buyers before saving as a draft or publishing immediately.
- **Incoming Orders Management:** View buyer orders for your listings and update fulfilment status (`Pending` → `Confirmed` → `Shipped` / `Ready for Pickup` → `Delivered` or `Cancelled`).

### AI-Assisted Pricing Assistant
- Backend-controlled pricing endpoint (`POST /pricing/suggest`) that combines direct costs (materials, labour, packaging, overhead) with craft category, craftsmanship cues, and hours spent.
- Returns a **suggested starting price**, a **fair price range**, a plain-language explanation, and a transparent disclaimer—keeping the artisan in full control with a one-tap **Use price** action back into the listing form.

---

## Tech Stack

| Layer | Technology |
| --- | --- |
| Mobile / Web / Desktop App | Flutter (Dart 3, Material 3) |
| Backend API | FastAPI (Python 3.13), Uvicorn, Pydantic v2 |
| Database | SQLite (with automatic non-destructive schema migrations) |
| Image Processing | Pillow (EXIF normalization, JPEG compression, 8 MB validation) |
| Auth | PBKDF2-HMAC-SHA256 password hashing + Bearer token sessions |
| Testing | `flutter_test`, `flutter analyze`, `pytest`, `httpx` |

---

## Project Structure

```text
Artesian/
├── Backend/
│   ├── main.py                # FastAPI routes (auth, catalog, products, favourites, orders, pricing)
│   ├── database.py            # SQLite schema, migrations, and transactional DB helpers
│   ├── test_main.py           # Pytest API integration test suite
│   ├── requirements.txt       # Python dependencies
│   └── uploads/               # Uploaded product images served at /uploads
├── lib/
│   ├── main.dart              # App entry point (Home = CustomerCatalogPage + AppStateScope)
│   ├── models/                # Product, AppUser, CartItem, MarketplaceOrder, PricingSuggestion
│   ├── services/              # product_service.dart (HTTP client with Bearer auth & BACKEND_URL)
│   ├── state/                 # app_state.dart (ChangeNotifier for auth, favourites, cart)
│   ├── theme/                 # app_theme.dart (Warm terracotta/cream Material 3 theme)
│   ├── widgets/               # common.dart (ProductImage, StatusChip, EmptyState, ErrorState, SectionCard)
│   └── screens/
│       ├── auth/              # auth_page.dart (Sign in, Register, Demo Artisan quick sign-in)
│       ├── customer/          # customer_catalog_page.dart, cart_page.dart, orders_page.dart
│       └── artisan/           # products_page.dart (My Market), add_product_page.dart, pricing_assistant_page.dart
├── test/
│   └── widget_test.dart       # Flutter unit and widget tests
├── docs/screenshots/          # App screenshots embedded in README
└── project_breif.md           # Full product requirements & vision document
```

---

## Getting Started (Local Development)

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart SDK `^3.11.4`)
- Python 3.11+
- Optional: Android Studio / Android Emulator for mobile testing

### 1. Start the FastAPI Backend

```powershell
cd Backend

# Create and activate virtual environment (first time only)
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt

# Run the API server
uvicorn main:app --reload --host 0.0.0.0 --port 8000
```

- Interactive Swagger API docs: `http://127.0.0.1:8000/docs`
- Demo Artisan account (seeded automatically):
  - **Email:** `artisan@kalagiri.local`
  - **Password:** `artisan123`

### 2. Run the Flutter App

In a second terminal from the project root, pass `--dart-define=BACKEND_URL=...` to point to your backend:

- **Android Emulator:**
  ```powershell
  flutter run -d emulator-5554 --dart-define=BACKEND_URL=http://10.0.2.2:8000
  ```
- **Chrome (Web):**
  ```powershell
  flutter run -d chrome --dart-define=BACKEND_URL=http://127.0.0.1:8000
  ```
- **Windows Desktop:**
  ```powershell
  flutter run -d windows --dart-define=BACKEND_URL=http://127.0.0.1:8000
  ```
- **Physical phone via ngrok:**
  ```powershell
  ngrok http 8000
  flutter run --dart-define=BACKEND_URL=https://<your-ngrok-domain>
  ```

---

## API Endpoints Overview

| Area | Method & Path | Description |
| --- | --- | --- |
| **Health** | `GET /` | Service health check |
| **Auth** | `POST /auth/register`, `POST /auth/login`, `POST /auth/logout`, `GET /auth/me` | Account registration, sign-in, session management |
| **Catalog** | `GET /categories`, `GET /catalog?q=&category=` | Public published craft listings & filtering |
| **Products** | `GET /products?mine=true`, `GET /products/{id}`, `POST /products`, `PUT /products/{id}`, `DELETE /products/{id}` | Seller listing CRUD with ownership checks |
| **Publishing** | `POST /products/{id}/publish`, `POST /products/{id}/unpublish` | Toggle listing between Draft and Live |
| **Photos** | `POST /products/{id}/photo`, `GET /uploads/{filename}` | Image validation, compression, replacement & serving |
| **Favourites** | `GET /favourites`, `POST /favourites/{product_id}`, `DELETE /favourites/{product_id}` | Save & retrieve favourite crafts |
| **Orders** | `POST /orders`, `GET /orders/buying`, `GET /orders/selling`, `PATCH /orders/{order_id}/status` | Atomic checkout, buyer history, seller order fulfilment |
| **Pricing AI** | `POST /pricing/suggest` | Craft-aware suggested price, fair range, and breakdown |

---

## Running Tests & Static Analysis

```powershell
# Backend integration tests (pytest)
cd Backend
.\.venv\Scripts\python.exe -m pytest -v test_main.py

# Flutter static analysis & widget/unit tests
cd ..
flutter analyze
flutter test
```

---

## Deployment

### Backend
Deploy `Backend/` to any Python host with persistent disk/volume support (e.g., **Railway**, **Render**, **Fly.io**, or a VPS):
- **Root Directory:** `Backend`
- **Build Command:** `pip install -r requirements.txt`
- **Start Command:** `uvicorn main:app --host 0.0.0.0 --port $PORT`

### Flutter Releases
- **Android APK (direct install / demo):**
  ```powershell
  flutter build apk --release --dart-define=BACKEND_URL=https://<your-backend-domain>
  ```
- **Google Play Store (AAB):** Update `applicationId` and release signing config in `android/app/build.gradle.kts`, then run:
  ```powershell
  flutter build appbundle --release --dart-define=BACKEND_URL=https://<your-backend-domain>
  ```
- **Web:** Add your production frontend origin to `CORSMiddleware` in `Backend/main.py`, then run:
  ```powershell
  flutter build web --release --dart-define=BACKEND_URL=https://<your-backend-domain>
  ```
