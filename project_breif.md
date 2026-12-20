# Artisan Marketplace App

## Project Overview and Product Requirements

**Project type:** Mobile marketplace application\
**Primary users:** Local artisans, independent craft sellers, and
everyday consumers\
**Known technology stack:** Flutter, FastAPI (Python), SQLite\
**AI capability:** AI-powered craft/product pricing assistant\
**Document purpose:** Working project brief for product design,
development, and future portfolio documentation

------------------------------------------------------------------------

## 1. Project Vision

The Artisan Marketplace is a simple, accessible marketplace where
**anyone can buy and anyone can sell handmade crafts and locally made
products**.

The app should make it easy for local artisans and small vendors to
bring their products online without needing technical knowledge or
experience with complicated e-commerce platforms. At the same time,
consumers should be able to discover interesting crafts and purchase
them through a straightforward shopping experience.

The product should feel welcoming and practical rather than like a
complicated business-management tool. Its design should prioritise
clarity, trust, accessibility, and ease of use.

## 2. Core Concept

The application has two connected experiences:

-   **Product Listing / Home:** The landing page displays products
    listed by sellers across the platform. Anyone using the app can
    browse these products and buy from their respective sellers.
-   **My Market / Sell:** An app-bar icon takes a user to a
    seller-focused page where they can list and manage their own crafts.
    Products they publish become visible in the shared product listing,
    where other users can discover and buy them.

A person does not need to be exclusively a buyer or a seller. The same
user can shop for products and also list their own crafts.

### Example user journey

1.  A user opens the app and sees products listed by people across the
    marketplace.
2.  They browse the products and open one to view its details.
3.  They decide whether to buy it.
4.  If they also make crafts, they tap the marketplace/selling icon in
    the app bar.
5.  They add a product with its photos, name, description, price, and
    other relevant information.
6.  Once published, the product appears in the shared product listing
    and can be discovered by other users.

## 3. Product Goals

1.  **Make selling approachable:** A local artisan should be able to
    list a product without navigating a complicated setup.
2.  **Make buying straightforward:** Consumers should be able to
    discover products, understand what they are buying, and purchase
    with minimal friction.
3.  **Support everyone:** Users can switch naturally between being
    buyers and sellers.
4.  **Give crafts visibility:** Listings should be presented clearly and
    attractively so that individual artisans and their products can be
    discovered.
5.  **Build trust:** Product information, seller identity, pricing, and
    order communication should be clear.
6.  **Design for accessibility:** Use readable typography, clear labels,
    familiar icons, sensible touch targets, and simple language.

## 4. Intended Users

### Artisans and local vendors

People who make or sell handmade crafts, traditional products, artwork,
home décor, accessories, textiles, or other locally produced goods. Some
may have limited experience with digital platforms.

Their needs: - A simple way to create a seller listing. - Clear guidance
when adding product details. - A way to upload and manage product
photos. - Easy access to their listed products and order information. -
Confidence that their products can be discovered by customers.

### Consumers

People who want to browse and purchase crafts and locally made products.

Their needs: - An easy-to-understand product discovery page. - Clear
product photos, descriptions, prices, and seller details. - A simple way
to save or revisit products. - A clear purchase and order-tracking
experience.

## 5. Main App Structure

### 5.1 Home --- Product Listing Page

The product listing page is the app's landing page and the primary
shopping experience.

**Purpose:** Help users discover products listed by all sellers on the
platform.

Suggested content: - A simple top app bar with the app identity and key
actions. - A prominent search field. - Product categories or browsing
shortcuts. - A product grid or list with clear product photography. -
Product name and price displayed directly on each card. - Optional
seller/location information where appropriate. - A clear way to open a
product's detail page.

**Product card information:** - Product image. - Product name. -
Price. - Optional short label, such as category or location. - Optional
favourite/save control.

**Design guidance:** - Let product photography do most of the visual
work. - Avoid overcrowding cards with too much text. - Keep prices easy
to spot. - Use consistent image proportions and spacing. - Provide
useful empty, loading, and error states.

### 5.2 My Market --- Seller Page

An icon in the Home app bar opens the user's seller area, referred to in
this brief as **My Market**. The final name and icon can be decided
during UI design.

**Purpose:** Let any user list and manage the crafts they want to sell.

Suggested content: - A clear page title and short explanation. - A
prominent **Add Product** action. - A list/grid of the user's own
products. - Listing status, such as active or draft, if those states are
implemented. - Actions to view, edit, or remove a listing. - Order or
sales information when order management is implemented.

The page should not feel like a complex seller dashboard. Keep the most
common task---adding a product---obvious and easy to reach.

### 5.3 Add / Edit Product

The listing flow should be short, guided, and easy to understand.

Suggested fields: - Product photos. - Product name. - Category. -
Description. - Price. - Available quantity or stock, if applicable. -
Optional product attributes relevant to the category.

Suggested flow: 1. Add or take product photos. 2. Enter the product
name. 3. Choose a category. 4. Add a short description. 5. Enter the
price and any required availability details. 6. Preview the listing. 7.
Publish it.

Use plain-language labels and helpful examples. Avoid asking for
information that is not necessary to publish a basic listing. Allow
users to understand which fields are required.

### 5.4 Product Details

When a consumer selects a product card, show a dedicated detail page.

Suggested information: - Large product images. - Product name and
price. - Description. - Seller information. - Availability. - Relevant
product attributes. - A clear purchase action.

The page should help customers make an informed decision without
overwhelming them.

### 5.5 Buying and Orders

The core concept includes allowing consumers to buy listed products. The
exact checkout and fulfilment approach has not yet been decided.

Features to define during implementation: - Cart versus direct
purchase. - Payment method or payment provider. - Delivery, pickup, or
seller-arranged fulfilment. - Order confirmation. - Buyer order history
and status. - Seller view of incoming orders. - Cancellation, returns,
and refund rules.

These decisions should be made before implementing a production checkout
flow.

## 6. Key User Flows

### Buyer flow

Home → Browse/search products → Open product → Review details → Purchase
→ View order status

### Seller flow

Home → Tap My Market icon → Add Product → Enter details and photos →
Preview → Publish → Listing appears on Home

### User who is both buyer and seller

The same account can use the buyer experience and the seller experience.
There should not be a requirement to create separate accounts or choose
a permanent buyer/seller role unless a later business or compliance
requirement makes that necessary.

## 7. UI/UX Design Principles

The central design challenge is to make the app feel modern and polished
while remaining comfortable for local artisans who may not be familiar
with e-commerce apps.

### Simplicity first

-   Keep navigation predictable.
-   Use familiar patterns.
-   Make the main actions obvious.
-   Avoid unnecessary screens and steps.
-   Prefer clear wording over technical terminology.

### Accessible interaction

-   Use readable text sizes and strong contrast.
-   Make buttons and touch targets comfortably large.
-   Pair icons with labels when an icon's meaning may not be obvious.
-   Show validation messages beside the relevant field.
-   Do not rely on colour alone to communicate status.
-   Support different screen sizes.

### Product-first visual design

-   Use clean product cards and consistent image layouts.
-   Give product photos enough space.
-   Keep backgrounds and decoration restrained.
-   Use typography and spacing to create hierarchy.
-   Make the interface feel warm, trustworthy, and contemporary.

### Friendly seller experience

-   Make **Add Product** easy to find.
-   Break listing creation into manageable steps if the form becomes
    long.
-   Explain fields with short hints and examples.
-   Provide a preview before publishing.
-   Confirm when a listing is successfully published.
-   Make editing and removing a listing straightforward.

### Trust and transparency

-   Show clear prices and product descriptions.
-   Present seller information consistently.
-   Communicate availability and order status clearly.
-   Avoid misleading product imagery or unclear charges.

## 8. AI-Powered Pricing Assistant

The project also includes the idea of an AI-powered pricing assistant.

**Intended purpose:** Help artisans who are unsure how to price their
crafts choose a reasonable starting price.

A possible user experience: 1. The seller enters a product name and
description. 2. The assistant uses the available product information to
suggest a price or price range. 3. The seller reviews the suggestion. 4.
The seller can accept it, edit it, or ignore it and enter their own
price.

**Important product principle:** The AI should assist the artisan, not
decide the price for them. The seller must remain in control.

The exact model, input fields, pricing methodology, and data sources
still need to be specified. Any estimate should be presented as a
suggestion rather than a guaranteed market value. The app should avoid
implying that an AI estimate is an appraisal or a promise that the
product will sell at that price.

## 9. Known Technology Stack

The project has previously been associated with the following stack:

  Layer                Technology
  -------------------- ------------------------------
  Mobile application   Flutter
  Backend API          FastAPI (Python)
  Database             SQLite
  AI feature           AI-powered pricing assistant

This is the known project stack, not a final deployment architecture.
The database and hosting approach may need to evolve if the marketplace
grows to support many artisans, products, orders, and images.

### Architecture concept

-   The Flutter app provides the buyer and seller interfaces.
-   The FastAPI backend handles application operations and exposes API
    endpoints.
-   The database stores application records such as users, product
    listings, and orders.
-   Product image files should be handled through an appropriate
    file/object-storage solution rather than assuming that the
    relational database should store large image files directly.
-   The pricing assistant is accessed through a backend-controlled
    integration so credentials and model logic are not exposed in the
    mobile app.

The production hosting, authentication provider, image storage provider,
payment provider, and final database choice remain open decisions.

## 10. Suggested Data Entities

These are conceptual entities to guide backend planning; they are not a
claim about the current database schema.

### User

-   User ID
-   Name
-   Contact details
-   Profile image, if supported
-   Account creation date

### Product

-   Product ID
-   Seller/user ID
-   Name
-   Description
-   Category
-   Price
-   Image references
-   Availability/stock
-   Listing status
-   Created and updated timestamps

### Order

-   Order ID
-   Buyer/user ID
-   Seller/user ID
-   Ordered product items
-   Total amount
-   Payment status
-   Fulfilment details
-   Order status
-   Created timestamp

### Product image

-   Image ID
-   Product ID
-   Storage reference/URL
-   Display order

### Favourite (optional)

-   User ID
-   Product ID
-   Created timestamp

The exact fields and relationships should be refined when the buying,
payment, and fulfilment flows are decided.

## 11. Functional Requirements

### Initial core requirements

-   Users can browse products listed by all sellers.
-   Users can open a product and view its details.
-   Users can access My Market from the Home app bar.
-   Users can create a product listing.
-   Published listings appear in the shared product listing.
-   Sellers can view and manage their own listings.
-   A user can act as both a buyer and a seller.

### Requirements to define or implement next

-   Account registration and sign-in.
-   Search and category filtering.
-   Product favourites.
-   Cart and checkout.
-   Payment processing.
-   Order management and status updates.
-   Delivery or pickup coordination.
-   Seller profiles and contact options.
-   Ratings, reviews, and reporting.
-   Notifications.
-   Listing moderation and prohibited-item handling.
-   AI pricing assistant behaviour and evaluation.

## 12. Non-Functional Requirements

-   **Usability:** Core tasks should be understandable without training.
-   **Performance:** Product lists and images should load efficiently,
    including on slower connections.
-   **Reliability:** Listing creation and order operations should
    provide clear success and failure feedback.
-   **Security:** Protect accounts, personal information, API
    credentials, and transaction-related data.
-   **Scalability:** Keep the backend and storage design suitable for
    growth beyond a small demonstration.
-   **Maintainability:** Separate UI, API, data, and AI responsibilities
    cleanly.
-   **Accessibility:** Support readable layouts, clear contrast, and
    comfortable touch interactions.

## 13. MVP Scope

A sensible first version should prove the central marketplace loop
before adding every possible e-commerce feature.

### MVP --- build first

1.  Basic user registration/sign-in.
2.  Home page showing products from all sellers.
3.  Product detail page.
4.  My Market page.
5.  Add, edit, and delete product listings.
6.  Product images and basic product information.
7.  Published products visible to other users.
8.  Basic seller identity on listings.

### Next phase

1.  Search and category filters.
2.  Favourites.
3.  Cart or direct purchase.
4.  Order creation and order history.
5.  Seller order management.
6.  AI pricing assistant.

### Later enhancements

1.  Integrated payments.
2.  Delivery and fulfilment integrations.
3.  Ratings and reviews.
4.  Notifications and messaging.
5.  Artisan stories or shop profiles.
6.  Multilingual interface and further accessibility improvements.
7.  More advanced product discovery and recommendations.

The order of these phases can change depending on the intended demo,
available time, and whether the first release must support real
transactions.

## 14. Important Open Product Decisions

The following decisions are not yet established and should be confirmed
before they are treated as requirements:

-   Will users need an account to browse, or only to buy and sell?
-   Will checkout use a cart or a direct **Buy Now** flow?
-   Will the app process payments, or will buyers contact sellers to
    arrange payment?
-   Who handles delivery, shipping charges, and returns?
-   Which product categories and listing rules will be supported?
-   Will sellers have public profiles or individual shop pages?
-   Will the app support multiple languages?
-   What exact information will the AI pricing assistant use?
-   Where will product images be stored?
-   What production database and hosting setup will be used?

## 15. Product Success Criteria

The product should be considered successful when:

-   A first-time user can understand how to browse products without
    assistance.
-   A local artisan can create and publish a basic listing with minimal
    effort.
-   A published listing appears in the shared product feed.
-   A user can move between buying and selling without confusion.
-   Product cards and detail pages make essential information easy to
    understand.
-   The app remains usable on common mobile devices and slower internet
    connections.

## 16. One-Sentence Project Description

A user-friendly mobile marketplace that connects local artisans and
everyday consumers, allowing anyone to discover, buy, and sell handmade
crafts through a simple platform with an AI-assisted product pricing
feature.

------------------------------------------------------------------------

## 17. Current Project Summary

The defining idea is **one shared marketplace for everyone**: the Home
page displays products from all sellers, while the My Market area lets
any user publish and manage their own crafts. The most important design
priority is to make listing and buying feel effortless, especially for
local artisans who may not be comfortable with complicated digital
tools.

This document captures the concept and proposed product requirements
based on the information currently established. Items marked as
suggested, optional, or open decisions should be treated as planning
recommendations---not as features already implemented.
