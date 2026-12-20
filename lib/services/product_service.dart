import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:artesian/models/order.dart';
import 'package:artesian/models/user.dart';

const backendUrl = String.fromEnvironment(
  'BACKEND_URL',
  defaultValue: 'https://polyester-pants-rover.ngrok-free.dev',
);
// For local Android emulator without ngrok, pass:
// --dart-define=BACKEND_URL=http://10.0.2.2:8000

/// ngrok free tier serves an HTML warning page unless this header is sent.
const apiHeaders = {'ngrok-skip-browser-warning': 'true'};
const jsonHeaders = {...apiHeaders, 'Content-Type': 'application/json'};

String? _authToken;

String? get currentAuthToken => _authToken;

void setAuthToken(String? token) {
  _authToken = token;
}

Map<String, String> _headers({bool json = false}) {
  return {
    ...apiHeaders,
    if (json) 'Content-Type': 'application/json',
    if (_authToken != null && _authToken!.isNotEmpty)
      'Authorization': 'Bearer $_authToken',
  };
}

String _errorDetail(http.Response response, String fallback) {
  try {
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is Map && decoded['detail'] != null) {
      final detail = decoded['detail'];
      if (detail is String && detail.trim().isNotEmpty) return detail;
      if (detail is List && detail.isNotEmpty) {
        final first = detail.first;
        if (first is Map && first['msg'] != null) {
          return first['msg'].toString();
        }
      }
    }
  } catch (_) {}
  return '$fallback (${response.statusCode})';
}

// ---------------------------------------------------------------------------
// Auth
// ---------------------------------------------------------------------------

Future<({String token, AppUser user})> registerUser({
  required String name,
  required String email,
  required String password,
  String phone = '',
}) async {
  final response = await http
      .post(
        Uri.parse('$backendUrl/auth/register'),
        headers: _headers(json: true),
        body: jsonEncode({
          'name': name,
          'email': email,
          'password': password,
          'phone': phone,
        }),
      )
      .timeout(const Duration(seconds: 15));

  if (response.statusCode != 201) {
    throw Exception(_errorDetail(response, 'Could not create account'));
  }

  final body =
      jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  return (
    token: body['token'].toString(),
    user: AppUser.fromJson(Map<String, dynamic>.from(body['user'] as Map)),
  );
}

Future<({String token, AppUser user})> loginUser({
  required String email,
  required String password,
}) async {
  final response = await http
      .post(
        Uri.parse('$backendUrl/auth/login'),
        headers: _headers(json: true),
        body: jsonEncode({'email': email, 'password': password}),
      )
      .timeout(const Duration(seconds: 15));

  if (response.statusCode != 200) {
    throw Exception(_errorDetail(response, 'Could not sign in'));
  }

  final body =
      jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  return (
    token: body['token'].toString(),
    user: AppUser.fromJson(Map<String, dynamic>.from(body['user'] as Map)),
  );
}

Future<void> logoutUser() async {
  if (_authToken == null) return;
  try {
    await http
        .post(Uri.parse('$backendUrl/auth/logout'), headers: _headers())
        .timeout(const Duration(seconds: 10));
  } catch (_) {}
}

// ---------------------------------------------------------------------------
// Products
// ---------------------------------------------------------------------------

Future<List<dynamic>> fetchProducts({bool mine = false}) async {
  final uri = Uri.parse(
    '$backendUrl/products',
  ).replace(queryParameters: mine ? {'mine': 'true'} : null);
  final response = await http
      .get(uri, headers: _headers())
      .timeout(const Duration(seconds: 15));

  if (response.statusCode != 200) {
    throw Exception(_errorDetail(response, 'Could not load products'));
  }
  return jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
}

Future<List<dynamic>> fetchPublishedProducts({
  String? query,
  String? category,
}) async {
  final params = <String, String>{};
  if (query != null && query.trim().isNotEmpty) {
    params['q'] = query.trim();
  }
  if (category != null &&
      category.trim().isNotEmpty &&
      category.trim().toLowerCase() != 'all') {
    params['category'] = category.trim();
  }
  final uri = Uri.parse(
    '$backendUrl/catalog',
  ).replace(queryParameters: params.isEmpty ? null : params);
  final response = await http
      .get(uri, headers: _headers())
      .timeout(const Duration(seconds: 15));

  if (response.statusCode != 200) {
    throw Exception(_errorDetail(response, 'Could not load marketplace'));
  }

  return jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
}

Future<Map<String, dynamic>> fetchProductById(int id) async {
  final response = await http
      .get(Uri.parse('$backendUrl/products/$id'), headers: _headers())
      .timeout(const Duration(seconds: 15));

  if (response.statusCode != 200) {
    throw Exception(_errorDetail(response, 'Could not load product'));
  }

  return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
}

Future<Map<String, dynamic>> createProduct({
  required String name,
  required String material,
  String category = 'Handcrafted',
  required int pricePaise,
  required int quantity,
  required String description,
  required String artisan,
  bool publishImmediately = false,
}) async {
  final response = await http
      .post(
        Uri.parse('$backendUrl/products'),
        headers: _headers(json: true),
        body: jsonEncode({
          'name': name,
          'material': material,
          'category': category,
          'price_paise': pricePaise,
          'quantity': quantity,
          'description': description,
          'artisan': artisan,
          'published': publishImmediately ? 1 : 0,
        }),
      )
      .timeout(const Duration(seconds: 15));

  if (response.statusCode != 201) {
    throw Exception(_errorDetail(response, 'Could not add product'));
  }

  return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
}

Future<Map<String, dynamic>> updateProduct({
  required int id,
  required String name,
  required String material,
  String? category,
  required int pricePaise,
  required int quantity,
  required String description,
  required String artisan,
  bool? published,
}) async {
  final payload = <String, dynamic>{
    'name': name,
    'material': material,
    'price_paise': pricePaise,
    'quantity': quantity,
    'description': description,
    'artisan': artisan,
  };
  if (category != null) payload['category'] = category;
  if (published != null) payload['published'] = published ? 1 : 0;

  final response = await http
      .put(
        Uri.parse('$backendUrl/products/$id'),
        headers: _headers(json: true),
        body: jsonEncode(payload),
      )
      .timeout(const Duration(seconds: 15));

  if (response.statusCode != 200) {
    throw Exception(_errorDetail(response, 'Could not update product'));
  }

  return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
}

Future<void> deleteProduct(int id) async {
  final response = await http
      .delete(Uri.parse('$backendUrl/products/$id'), headers: _headers())
      .timeout(const Duration(seconds: 15));

  if (response.statusCode != 200) {
    throw Exception(_errorDetail(response, 'Could not delete product'));
  }
}

Future<Map<String, dynamic>> publishProduct(int id) async {
  final response = await http
      .post(
        Uri.parse('$backendUrl/products/$id/publish'),
        headers: _headers(),
      )
      .timeout(const Duration(seconds: 15));

  if (response.statusCode != 200) {
    throw Exception(_errorDetail(response, 'Could not publish product'));
  }

  return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
}

Future<Map<String, dynamic>> unpublishProduct(int id) async {
  final response = await http
      .post(
        Uri.parse('$backendUrl/products/$id/unpublish'),
        headers: _headers(),
      )
      .timeout(const Duration(seconds: 15));

  if (response.statusCode != 200) {
    throw Exception(_errorDetail(response, 'Could not move product to draft'));
  }

  return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
}

String productPhotoUrl(Map<String, dynamic> product) {
  final photoPath = product['photo_path'];
  if (photoPath is! String) {
    return '';
  }
  final trimmed = photoPath.trim();
  if (trimmed.isEmpty) {
    return '';
  }
  if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
    return trimmed;
  }
  final normalized = trimmed.startsWith('/') ? trimmed : '/$trimmed';
  return '$backendUrl$normalized';
}

Future<void> uploadProductPhoto({
  required int productId,
  required XFile photo,
}) async {
  final bytes = await photo.readAsBytes();
  final filename =
      photo.name.trim().isNotEmpty ? photo.name.trim() : 'photo.jpg';
  final request = http.MultipartRequest(
    'POST',
    Uri.parse('$backendUrl/products/$productId/photo'),
  );

  request.headers.addAll(_headers());
  request.files.add(
    http.MultipartFile.fromBytes('file', bytes, filename: filename),
  );

  final streamed = await request.send().timeout(const Duration(seconds: 30));
  final response = await http.Response.fromStream(streamed);

  if (response.statusCode != 200) {
    throw Exception(_errorDetail(response, 'Could not upload photo'));
  }
}

// ---------------------------------------------------------------------------
// Favourites
// ---------------------------------------------------------------------------

Future<Set<int>> fetchFavouriteIds() async {
  final response = await http
      .get(Uri.parse('$backendUrl/favourites'), headers: _headers())
      .timeout(const Duration(seconds: 15));

  if (response.statusCode != 200) {
    throw Exception(_errorDetail(response, 'Could not load saved items'));
  }

  final body =
      jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  final rawIds = body['ids'] as List<dynamic>? ?? const [];
  return rawIds.map((e) => (e as num).toInt()).toSet();
}

Future<void> addFavouriteProduct(int productId) async {
  final response = await http
      .post(
        Uri.parse('$backendUrl/favourites/$productId'),
        headers: _headers(),
      )
      .timeout(const Duration(seconds: 15));
  if (response.statusCode != 200) {
    throw Exception(_errorDetail(response, 'Could not save product'));
  }
}

Future<void> removeFavouriteProduct(int productId) async {
  final response = await http
      .delete(
        Uri.parse('$backendUrl/favourites/$productId'),
        headers: _headers(),
      )
      .timeout(const Duration(seconds: 15));
  if (response.statusCode != 200) {
    throw Exception(_errorDetail(response, 'Could not remove saved product'));
  }
}

// ---------------------------------------------------------------------------
// Orders
// ---------------------------------------------------------------------------

Future<List<MarketplaceOrder>> placeOrder({
  required List<({int productId, int quantity})> items,
  required String buyerName,
  required String buyerPhone,
  required String fulfilmentType,
  required String deliveryAddress,
  required String paymentMethod,
}) async {
  final response = await http
      .post(
        Uri.parse('$backendUrl/orders'),
        headers: _headers(json: true),
        body: jsonEncode({
          'items': items
              .map((i) => {'product_id': i.productId, 'quantity': i.quantity})
              .toList(),
          'buyer_name': buyerName,
          'buyer_phone': buyerPhone,
          'fulfilment_type': fulfilmentType,
          'delivery_address': deliveryAddress,
          'payment_method': paymentMethod,
        }),
      )
      .timeout(const Duration(seconds: 15));

  if (response.statusCode != 201) {
    throw Exception(_errorDetail(response, 'Could not place order'));
  }

  final body =
      jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  final rawOrders = body['orders'] as List<dynamic>? ?? const [];
  return rawOrders
      .map(
        (e) => MarketplaceOrder.fromJson(Map<String, dynamic>.from(e as Map)),
      )
      .toList();
}

Future<List<MarketplaceOrder>> fetchBuyerOrders() async {
  final response = await http
      .get(Uri.parse('$backendUrl/orders/buying'), headers: _headers())
      .timeout(const Duration(seconds: 15));

  if (response.statusCode != 200) {
    throw Exception(_errorDetail(response, 'Could not load your orders'));
  }

  final raw = jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
  return raw
      .map(
        (e) => MarketplaceOrder.fromJson(Map<String, dynamic>.from(e as Map)),
      )
      .toList();
}

Future<List<MarketplaceOrder>> fetchSellerOrders() async {
  final response = await http
      .get(Uri.parse('$backendUrl/orders/selling'), headers: _headers())
      .timeout(const Duration(seconds: 15));

  if (response.statusCode != 200) {
    throw Exception(_errorDetail(response, 'Could not load incoming orders'));
  }

  final raw = jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
  return raw
      .map(
        (e) => MarketplaceOrder.fromJson(Map<String, dynamic>.from(e as Map)),
      )
      .toList();
}

Future<MarketplaceOrder> updateOrderStatus({
  required int orderId,
  required String status,
}) async {
  final response = await http
      .patch(
        Uri.parse('$backendUrl/orders/$orderId/status'),
        headers: _headers(json: true),
        body: jsonEncode({'status': status}),
      )
      .timeout(const Duration(seconds: 15));

  if (response.statusCode != 200) {
    throw Exception(_errorDetail(response, 'Could not update order status'));
  }

  final body =
      jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  return MarketplaceOrder.fromJson(body);
}

// ---------------------------------------------------------------------------
// AI-Assisted Pricing
// ---------------------------------------------------------------------------

Future<PricingSuggestion> fetchPricingSuggestion({
  required double materialCost,
  required double labourCost,
  required double packagingCost,
  required double overheadCost,
  String name = '',
  String category = '',
  String material = '',
  String description = '',
  double hoursSpent = 0,
}) async {
  final response = await http
      .post(
        Uri.parse('$backendUrl/pricing/suggest'),
        headers: _headers(json: true),
        body: jsonEncode({
          'material_cost': materialCost,
          'labour_cost': labourCost,
          'packaging_cost': packagingCost,
          'overhead_cost': overheadCost,
          'name': name,
          'category': category,
          'material': material,
          'description': description,
          'hours_spent': hoursSpent,
        }),
      )
      .timeout(const Duration(seconds: 10));

  if (response.statusCode != 200) {
    throw Exception(_errorDetail(response, 'Could not get price suggestion'));
  }

  final body =
      jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  return PricingSuggestion.fromJson(body);
}
