class CartItem {
  final Map<String, dynamic> product;
  final int quantity;

  const CartItem({required this.product, required this.quantity});

  int get productId => (product['id'] as num).toInt();
  int get unitPricePaise => (product['price_paise'] as num).toInt();
  int get availableStock => (product['quantity'] as num).toInt();
  int get lineTotalPaise => unitPricePaise * quantity;

  CartItem copyWith({Map<String, dynamic>? product, int? quantity}) {
    return CartItem(
      product: product ?? this.product,
      quantity: quantity ?? this.quantity,
    );
  }
}

class OrderItemModel {
  final int id;
  final int? productId;
  final String productName;
  final String? photoPath;
  final int unitPricePaise;
  final int quantity;

  const OrderItemModel({
    required this.id,
    required this.productId,
    required this.productName,
    this.photoPath,
    required this.unitPricePaise,
    required this.quantity,
  });

  factory OrderItemModel.fromJson(Map<String, dynamic> json) {
    return OrderItemModel(
      id: (json['id'] as num).toInt(),
      productId: (json['product_id'] as num?)?.toInt(),
      productName: json['product_name']?.toString() ?? '',
      photoPath: json['photo_path'] as String?,
      unitPricePaise: (json['unit_price_paise'] as num).toInt(),
      quantity: (json['quantity'] as num).toInt(),
    );
  }
}

class MarketplaceOrder {
  final int id;
  final int? buyerId;
  final int? sellerId;
  final String buyerName;
  final String buyerPhone;
  final String fulfilmentType;
  final String deliveryAddress;
  final String paymentMethod;
  final String paymentStatus;
  final String status;
  final int totalPaise;
  final String createdAt;
  final List<OrderItemModel> items;

  const MarketplaceOrder({
    required this.id,
    required this.buyerId,
    required this.sellerId,
    required this.buyerName,
    required this.buyerPhone,
    required this.fulfilmentType,
    required this.deliveryAddress,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.status,
    required this.totalPaise,
    required this.createdAt,
    required this.items,
  });

  factory MarketplaceOrder.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List<dynamic>? ?? []);
    return MarketplaceOrder(
      id: (json['id'] as num).toInt(),
      buyerId: (json['buyer_id'] as num?)?.toInt(),
      sellerId: (json['seller_id'] as num?)?.toInt(),
      buyerName: json['buyer_name']?.toString() ?? '',
      buyerPhone: json['buyer_phone']?.toString() ?? '',
      fulfilmentType: json['fulfilment_type']?.toString() ?? 'delivery',
      deliveryAddress: json['delivery_address']?.toString() ?? '',
      paymentMethod: json['payment_method']?.toString() ?? 'cash_on_delivery',
      paymentStatus: json['payment_status']?.toString() ?? 'pending',
      status: json['status']?.toString() ?? 'pending',
      totalPaise: (json['total_paise'] as num).toInt(),
      createdAt: json['created_at']?.toString() ?? '',
      items: rawItems
          .map((e) => OrderItemModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

class PricingSuggestion {
  final double suggestedPrice;
  final double minPrice;
  final double maxPrice;
  final String explanation;
  final String disclaimer;
  final double directCost;
  final num marginPercent;
  final bool fromBackend;

  const PricingSuggestion({
    required this.suggestedPrice,
    required this.minPrice,
    required this.maxPrice,
    required this.explanation,
    required this.disclaimer,
    required this.directCost,
    required this.marginPercent,
    this.fromBackend = true,
  });

  factory PricingSuggestion.fromJson(Map<String, dynamic> json) {
    final breakdown = (json['breakdown'] as Map<String, dynamic>?) ?? const {};
    final suggested = (json['suggested_price'] as num).toDouble();
    return PricingSuggestion(
      suggestedPrice: suggested,
      minPrice: (json['price_range_min'] as num?)?.toDouble() ?? suggested * 0.85,
      maxPrice: (json['price_range_max'] as num?)?.toDouble() ?? suggested * 1.15,
      explanation: json['explanation']?.toString() ?? '',
      disclaimer:
          json['disclaimer']?.toString() ??
          'This is a starting suggestion only. You stay in control of your final price.',
      directCost: (breakdown['direct_cost'] as num?)?.toDouble() ?? 0,
      marginPercent: (breakdown['margin_percent'] as num?) ?? 35,
      fromBackend: true,
    );
  }
}
