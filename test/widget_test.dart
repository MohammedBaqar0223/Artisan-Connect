import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:artesian/main.dart';
import 'package:artesian/models/order.dart';
import 'package:artesian/models/product.dart';
import 'package:artesian/screens/artisan/add_product_page.dart';
import 'package:artesian/screens/auth/auth_page.dart';
import 'package:artesian/screens/customer/cart_page.dart';
import 'package:artesian/screens/customer/customer_catalog_page.dart';
import 'package:artesian/state/app_state.dart';

void main() {
  group('productPhotoUrl', () {
    test('uses backendUrl when photo_path is a relative path', () {
      final product = {'photo_path': '/uploads/demo.jpg'};
      expect(productPhotoUrl(product), '$backendUrl/uploads/demo.jpg');
    });

    test('normalizes relative path without leading slash', () {
      final product = {'photo_path': 'uploads/demo.jpg'};
      expect(productPhotoUrl(product), '$backendUrl/uploads/demo.jpg');
    });

    test('preserves full http/https photo URLs', () {
      final product = {'photo_path': 'https://cdn.example.com/vase.jpg'};
      expect(productPhotoUrl(product), 'https://cdn.example.com/vase.jpg');
    });

    test('returns empty string for null or blank photo_path', () {
      expect(productPhotoUrl({'photo_path': null}), '');
      expect(productPhotoUrl({'photo_path': '   '}), '');
    });
  });

  group('Models & AppState', () {
    test('Product.fromJson parses category, published and blank artisan', () {
      final p = Product.fromJson({
        'id': 1,
        'name': 'Clay Pot',
        'material': 'Terracotta',
        'category': 'Pottery',
        'price_paise': 45000,
        'quantity': 3,
        'description': null,
        'artisan': '   ',
        'published': 1,
        'seller_id': 2,
      });

      expect(p.id, 1);
      expect(p.category, 'Pottery');
      expect(p.artisan, 'Artisan Studio');
      expect(p.description, '');
      expect(p.published, isTrue);
      expect(p.sellerId, 2);
    });

    test('AppState cart respects available stock and updates totals', () {
      final state = AppState();
      final product = {
        'id': 10,
        'name': 'Bamboo Basket',
        'price_paise': 35000,
        'quantity': 2,
      };

      state.addToCart(product);
      state.addToCart(product);
      state.addToCart(product); // should cap at stock=2

      expect(state.cartCount, 2);
      expect(state.cartTotalPaise, 70000);

      state.setCartQuantity(10, 1);
      expect(state.cartCount, 1);

      state.removeFromCart(10);
      expect(state.cartItems, isEmpty);
    });

    test('PricingSuggestion.fromJson parses range and breakdown', () {
      final s = PricingSuggestion.fromJson({
        'suggested_price': 540.0,
        'price_range_min': 480.0,
        'price_range_max': 620.0,
        'explanation': 'Test explanation',
        'disclaimer': 'Suggestion only',
        'breakdown': {'direct_cost': 400.0, 'margin_percent': 35},
      });
      expect(s.suggestedPrice, 540.0);
      expect(s.minPrice, 480.0);
      expect(s.maxPrice, 620.0);
      expect(s.directCost, 400.0);
    });
  });

  testWidgets('pricing assistant renders, recalculates, and applies price', (
    tester,
  ) async {
    double? appliedPrice;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  appliedPrice = await Navigator.of(context).push<double>(
                    MaterialPageRoute(
                      builder: (_) => const PricingAssistantPage(
                        initialCategory: 'Pottery',
                        allowApply: true,
                      ),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('Pricing assistant'), findsOneWidget);
    expect(find.text('Suggested price'), findsOneWidget);
    expect(find.text('Your costs'), findsOneWidget);
    // Default inputs: 100 + 80 + 20 + 30 = 230; 230 * 1.35 = 310.50
    expect(find.text('\u20B9310.50'), findsOneWidget);

    // Update material cost from 100 to 200 -> directCost = 330, suggested = 445.50
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Material cost'),
      '200',
    );
    await tester.pumpAndSettle();
    expect(find.text('\u20B9445.50'), findsOneWidget);

    // Negative sign is rejected by formatter / parser
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Material cost'),
      '-500',
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('₹-'), findsNothing);

    // Apply suggested price back to caller
    await tester.tap(find.textContaining('as my price'));
    await tester.pumpAndSettle();
    expect(appliedPrice, isNotNull);
    expect(appliedPrice! > 0, isTrue);
  });

  testWidgets('add product form validates required fields and shows preview', (
    tester,
  ) async {
    final state = AppState();
    await tester.pumpWidget(
      AppStateScope(
        state: state,
        child: const MaterialApp(home: AddProductPage()),
      ),
    );

    await tester.tap(find.text('Add product'));
    await tester.pump();

    expect(find.text('Enter a product name'), findsOneWidget);
    expect(find.text('Enter the material'), findsOneWidget);
    expect(find.text('Enter a valid price'), findsOneWidget);
    expect(find.text('0 – 1,000,000'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Product name *'),
      'Clay Diya Set',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Material *'),
      'Terracotta',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Price *'),
      '250',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Quantity *'),
      '12',
    );

    await tester.tap(find.text('Preview'));
    await tester.pumpAndSettle();

    expect(find.text('Listing preview'), findsOneWidget);
    expect(find.text('Clay Diya Set'), findsWidgets);
    expect(find.text('Publish now'), findsOneWidget);
  });

  testWidgets('product detail page adds item to cart and handles blank artisan', (
    tester,
  ) async {
    final state = AppState();
    await tester.pumpWidget(
      AppStateScope(
        state: state,
        child: const MaterialApp(
          home: ProductDetailPage(
            product: {
              'id': 7,
              'name': 'Handwoven Shawl',
              'material': 'Wool',
              'category': 'Textiles',
              'price_paise': 125000,
              'quantity': 4,
              'description': '',
              'artisan': '   ',
              'photo_path': null,
            },
          ),
        ),
      ),
    );

    expect(find.text('Handwoven Shawl'), findsOneWidget);
    expect(find.text('Textiles'), findsOneWidget);
    expect(find.text('by Artisan Studio'), findsOneWidget);
    expect(find.text('A handcrafted artisan product.'), findsOneWidget);

    await tester.tap(find.text('Add to cart'));
    await tester.pump();
    expect(state.cartCount, 1);
  });

  testWidgets('cart page displays added items and total', (tester) async {
    final state = AppState();
    state.addToCart({
      'id': 2,
      'name': 'Brass Lamp',
      'price_paise': 60000,
      'quantity': 5,
      'photo_path': null,
    }, quantity: 2);

    await tester.pumpWidget(
      AppStateScope(
        state: state,
        child: const MaterialApp(home: CartPage()),
      ),
    );

    expect(find.text('Your cart (2)'), findsOneWidget);
    expect(find.text('Brass Lamp'), findsOneWidget);
    expect(find.text('\u20B91200.00'), findsOneWidget);
    expect(find.text('Proceed to checkout'), findsOneWidget);
  });

  testWidgets('auth page toggles between sign in and register', (tester) async {
    final state = AppState();
    await tester.pumpWidget(
      AppStateScope(
        state: state,
        child: const MaterialApp(home: AuthPage()),
      ),
    );

    expect(find.text('Sign in'), findsWidgets);
    expect(find.text('Quick sign in as Demo Artisan'), findsOneWidget);

    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();
    expect(find.text('Full name or studio name'), findsOneWidget);
  });
}
