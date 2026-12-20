const kProductCategories = <String>[
  'Pottery',
  'Textiles',
  'Woodwork',
  'Jewellery',
  'Home Decor',
  'Baskets',
  'Art',
  'Food & Craft',
  'Handcrafted',
  'Other',
];

class Product {
  final int id;
  final String name;
  final String material;
  final String category;
  final int pricePaise;
  final int quantity;
  final String? photoPath;
  final String description;
  final String artisan;
  final bool published;
  final int? sellerId;

  const Product({
    required this.id,
    required this.name,
    required this.material,
    this.category = 'Handcrafted',
    required this.pricePaise,
    required this.quantity,
    this.photoPath,
    required this.description,
    required this.artisan,
    required this.published,
    this.sellerId,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    final artisanRaw = json['artisan']?.toString().trim() ?? '';
    final categoryRaw = json['category']?.toString().trim() ?? '';
    return Product(
      id: (json['id'] as num).toInt(),
      name: json['name']?.toString() ?? '',
      material: json['material']?.toString() ?? '',
      category: categoryRaw.isEmpty ? 'Handcrafted' : categoryRaw,
      pricePaise: (json['price_paise'] as num).toInt(),
      quantity: (json['quantity'] as num).toInt(),
      photoPath: json['photo_path'] as String?,
      description: json['description']?.toString() ?? '',
      artisan: artisanRaw.isEmpty ? 'Artisan Studio' : artisanRaw,
      published: json['published'] == 1 || json['published'] == true,
      sellerId: (json['seller_id'] as num?)?.toInt(),
    );
  }
}
