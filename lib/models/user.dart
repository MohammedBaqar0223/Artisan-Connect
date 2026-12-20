class AppUser {
  final int id;
  final String name;
  final String email;
  final String phone;
  final String createdAt;

  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    this.createdAt = '',
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: (json['id'] as num).toInt(),
      name: json['name']?.toString() ?? 'Artisan',
      email: json['email']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      createdAt: json['created_at']?.toString() ?? '',
    );
  }
}
