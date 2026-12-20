import 'package:flutter/material.dart';
import 'package:artesian/models/order.dart';
import 'package:artesian/models/user.dart';
import 'package:artesian/services/product_service.dart';

class AppState extends ChangeNotifier {
  AppUser? _user;
  Set<int> _favouriteIds = {};
  final Map<int, CartItem> _cart = {};

  AppUser? get user => _user;
  bool get isSignedIn => _user != null;

  Set<int> get favouriteIds => Set.unmodifiable(_favouriteIds);
  bool isFavourite(int productId) => _favouriteIds.contains(productId);

  List<CartItem> get cartItems => _cart.values.toList(growable: false);
  int get cartCount =>
      _cart.values.fold(0, (sum, item) => sum + item.quantity);
  int get cartTotalPaise =>
      _cart.values.fold(0, (sum, item) => sum + item.lineTotalPaise);

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    final result = await loginUser(email: email, password: password);
    setAuthToken(result.token);
    _user = result.user;
    notifyListeners();
    await refreshFavourites();
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
    String phone = '',
  }) async {
    final result = await registerUser(
      name: name,
      email: email,
      password: password,
      phone: phone,
    );
    setAuthToken(result.token);
    _user = result.user;
    _favouriteIds = {};
    notifyListeners();
  }

  Future<void> signOut() async {
    await logoutUser();
    setAuthToken(null);
    _user = null;
    _favouriteIds = {};
    notifyListeners();
  }

  Future<void> refreshFavourites() async {
    if (!isSignedIn) {
      _favouriteIds = {};
      notifyListeners();
      return;
    }
    try {
      _favouriteIds = await fetchFavouriteIds();
      notifyListeners();
    } catch (_) {}
  }

  Future<bool> toggleFavourite(int productId) async {
    final currentlySaved = _favouriteIds.contains(productId);
    if (currentlySaved) {
      _favouriteIds = {..._favouriteIds}..remove(productId);
      notifyListeners();
      try {
        await removeFavouriteProduct(productId);
        return false;
      } catch (e) {
        _favouriteIds = {..._favouriteIds, productId};
        notifyListeners();
        rethrow;
      }
    } else {
      _favouriteIds = {..._favouriteIds, productId};
      notifyListeners();
      try {
        await addFavouriteProduct(productId);
        return true;
      } catch (e) {
        _favouriteIds = {..._favouriteIds}..remove(productId);
        notifyListeners();
        rethrow;
      }
    }
  }

  void addToCart(Map<String, dynamic> product, {int quantity = 1}) {
    final id = (product['id'] as num).toInt();
    final stock = (product['quantity'] as num).toInt();
    if (stock <= 0) return;

    final existing = _cart[id];
    final nextQty = ((existing?.quantity ?? 0) + quantity).clamp(1, stock);
    _cart[id] = CartItem(product: Map<String, dynamic>.from(product), quantity: nextQty);
    notifyListeners();
  }

  void setCartQuantity(int productId, int quantity) {
    final existing = _cart[productId];
    if (existing == null) return;
    if (quantity <= 0) {
      _cart.remove(productId);
    } else {
      final capped = quantity.clamp(1, existing.availableStock);
      _cart[productId] = existing.copyWith(quantity: capped);
    }
    notifyListeners();
  }

  void removeFromCart(int productId) {
    if (_cart.remove(productId) != null) {
      notifyListeners();
    }
  }

  void clearCart() {
    if (_cart.isNotEmpty) {
      _cart.clear();
      notifyListeners();
    }
  }
}

class AppStateScope extends InheritedNotifier<AppState> {
  const AppStateScope({
    super.key,
    required AppState state,
    required super.child,
  }) : super(notifier: state);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppStateScope>();
    assert(scope != null, 'AppStateScope not found in widget tree');
    return scope!.notifier!;
  }

  static AppState? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<AppStateScope>()
        ?.notifier;
  }
}
