import 'package:flutter/material.dart';
import 'package:artesian/models/order.dart';
import 'package:artesian/models/product.dart';
import 'package:artesian/screens/artisan/products_page.dart';
import 'package:artesian/screens/auth/auth_page.dart';
import 'package:artesian/screens/customer/cart_page.dart';
import 'package:artesian/screens/customer/orders_page.dart';
import 'package:artesian/services/product_service.dart';
import 'package:artesian/state/app_state.dart';
import 'package:artesian/theme/app_theme.dart';
import 'package:artesian/widgets/common.dart';

class CustomerCatalogPage extends StatefulWidget {
  const CustomerCatalogPage({super.key});

  @override
  State<CustomerCatalogPage> createState() => _CustomerCatalogPageState();
}

class _CustomerCatalogPageState extends State<CustomerCatalogPage> {
  late Future<List<dynamic>> catalogFuture;
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  String _selectedCategory = 'All';

  @override
  void initState() {
    super.initState();
    catalogFuture = fetchPublishedProducts();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void refreshCatalog() {
    setState(() {
      catalogFuture = fetchPublishedProducts();
    });
  }

  Future<void> _openMyMarket() async {
    final ok = await ensureSignedIn(
      context,
      reason: 'Sign in to open My Market and list or manage your own crafts.',
    );
    if (!ok || !mounted) return;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const ProductsPage()));
    if (mounted) refreshCatalog();
  }

  Future<void> _openOrders() async {
    final ok = await ensureSignedIn(
      context,
      reason: 'Sign in to view your purchase history and order status.',
    );
    if (!ok || !mounted) return;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const OrdersPage()));
    if (mounted) refreshCatalog();
  }

  Future<void> _toggleFavourite(int productId) async {
    final ok = await ensureSignedIn(
      context,
      reason: 'Sign in to save favourite crafts to revisit later.',
    );
    if (!ok || !mounted) return;
    try {
      final saved = await AppStateScope.of(context).toggleFavourite(productId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(
            saved ? 'Saved to favourites' : 'Removed from favourites',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  void _showAccountSheet() {
    final appState = AppStateScope.of(context);
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: AppColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        final user = appState.user;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.clay,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (user != null) ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    radius: 24,
                    backgroundColor: AppColors.terracotta,
                    child: Text(
                      user.name.isNotEmpty ? user.name[0].toUpperCase() : 'A',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  title: Text(
                    user.name,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(user.email),
                ),
                const Divider(height: 20),
                ListTile(
                  leading: const Icon(Icons.storefront_rounded),
                  title: const Text('My Market (Sell crafts)'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _openMyMarket();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.receipt_long_outlined),
                  title: const Text('My Orders'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _openOrders();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.favorite_outline_rounded),
                  title: Text('Saved Crafts (${appState.favouriteIds.length})'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    setState(() => _selectedCategory = 'Saved');
                  },
                ),
                const Divider(height: 20),
                OutlinedButton.icon(
                  onPressed: () async {
                    Navigator.pop(sheetCtx);
                    await appState.signOut();
                    if (mounted) {
                      if (_selectedCategory == 'Saved') {
                        setState(() => _selectedCategory = 'All');
                      }
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Signed out')),
                      );
                    }
                  },
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('Sign out'),
                ),
              ] else ...[
                const Text(
                  'Welcome to KalaGiri',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Sign in or create an account to save favourites, place orders, and list your own crafts in My Market.',
                  style: TextStyle(color: AppColors.muted, height: 1.4),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () async {
                    Navigator.pop(sheetCtx);
                    await Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AuthPage()),
                    );
                  },
                  icon: const Icon(Icons.login_rounded),
                  label: const Text('Sign in or create account'),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final categories = <String>['All', 'Saved', ...kProductCategories];

    return Scaffold(
      appBar: AppBar(
        title: const Text('KalaGiri'),
        actions: [
          FilledButton.tonalIcon(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 38),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            onPressed: _openMyMarket,
            icon: const Icon(Icons.storefront_rounded, size: 18),
            label: const Text('My Market'),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Cart',
            onPressed: () async {
              await Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const CartPage()));
              if (mounted) refreshCatalog();
            },
            icon: Badge(
              isLabelVisible: appState.cartCount > 0,
              label: Text('${appState.cartCount}'),
              child: const Icon(Icons.shopping_cart_outlined),
            ),
          ),
          IconButton(
            tooltip: appState.isSignedIn ? 'Account' : 'Sign in',
            onPressed: _showAccountSheet,
            icon: Icon(
              appState.isSignedIn
                  ? Icons.account_circle_rounded
                  : Icons.person_outline_rounded,
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: FutureBuilder<List<dynamic>>(
        future: catalogFuture,
        builder: (context, snapshot) {
          final loading = snapshot.connectionState != ConnectionState.done;
          final all = snapshot.data ?? const [];

          final q = _query.trim().toLowerCase();
          final products = all.where((p) {
            final id = (p['id'] as num).toInt();
            if (_selectedCategory == 'Saved') {
              if (!appState.isFavourite(id)) return false;
            } else if (_selectedCategory != 'All') {
              final cat = (p['category']?.toString() ?? 'Handcrafted')
                  .toLowerCase();
              if (cat != _selectedCategory.toLowerCase()) return false;
            }

            if (q.isEmpty) return true;
            return '${p['name']} ${p['material']} ${p['category']} ${p['artisan']} ${p['description']}'
                .toLowerCase()
                .contains(q);
          }).toList();

          return RefreshIndicator(
            onRefresh: () async {
              refreshCatalog();
              await catalogFuture.catchError((_) => <dynamic>[]);
            },
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: 'Search crafts, materials, artisans…',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear search',
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _query = '');
                                },
                              ),
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 46,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: categories.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final cat = categories[index];
                        final selected = _selectedCategory == cat;
                        return ChoiceChip(
                          avatar: cat == 'Saved'
                              ? Icon(
                                  selected
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  size: 16,
                                  color: selected
                                      ? AppColors.terracottaDark
                                      : AppColors.terracotta,
                                )
                              : null,
                          label: Text(cat),
                          selected: selected,
                          onSelected: (_) {
                            setState(() => _selectedCategory = cat);
                          },
                        );
                      },
                    ),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 10)),
                if (loading)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (snapshot.hasError)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: ErrorState(
                      title: 'Could not load marketplace',
                      error: 'Backend: $backendUrl\n${snapshot.error}',
                      onRetry: refreshCatalog,
                    ),
                  )
                else if (all.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      icon: Icons.storefront_outlined,
                      title: 'Nothing listed yet',
                      message:
                          'Be the first artisan to share a handmade piece in My Market.',
                      action: FilledButton.icon(
                        onPressed: _openMyMarket,
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Open My Market'),
                      ),
                    ),
                  )
                else if (products.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      icon: _selectedCategory == 'Saved'
                          ? Icons.favorite_border_rounded
                          : Icons.search_off_rounded,
                      title: _selectedCategory == 'Saved'
                          ? 'No saved crafts yet'
                          : 'No matching crafts',
                      message: _selectedCategory == 'Saved'
                          ? 'Tap the heart on any craft to save it here.'
                          : 'Try a different search term or category.',
                      action: OutlinedButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() {
                            _query = '';
                            _selectedCategory = 'All';
                          });
                        },
                        child: const Text('Show all crafts'),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                    sliver: SliverGrid.builder(
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 240,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            childAspectRatio: 0.66,
                          ),
                      itemCount: products.length,
                      itemBuilder: (context, index) {
                        final item = Map<String, dynamic>.from(
                          products[index] as Map,
                        );
                        final id = (item['id'] as num).toInt();
                        return _CatalogCard(
                          product: item,
                          isFavourite: appState.isFavourite(id),
                          onToggleFavourite: () => _toggleFavourite(id),
                          onOpen: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    ProductDetailPage(product: item),
                              ),
                            );
                            if (mounted) refreshCatalog();
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CatalogCard extends StatelessWidget {
  final Map<String, dynamic> product;
  final bool isFavourite;
  final VoidCallback onToggleFavourite;
  final VoidCallback onOpen;

  const _CatalogCard({
    required this.product,
    required this.isFavourite,
    required this.onToggleFavourite,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final id = (product['id'] as num).toInt();
    final photoUrl = productPhotoUrl(product);
    final price = (product['price_paise'] as num) / 100;
    final quantity = (product['quantity'] as num).toInt();
    final artisanRaw = product['artisan']?.toString().trim() ?? '';
    final artisan = artisanRaw.isEmpty ? 'Artisan Studio' : artisanRaw;
    final categoryRaw = product['category']?.toString().trim() ?? '';
    final category = categoryRaw.isEmpty ? 'Handcrafted' : categoryRaw;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Hero(
                    tag: 'catalog-$id',
                    child: ProductImage(url: photoUrl, iconSize: 48),
                  ),
                  if (quantity <= 3)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: StatusChip(
                        label: quantity == 0 ? 'Sold out' : 'Only $quantity left',
                        icon: Icons.local_fire_department_rounded,
                        color: Colors.white,
                        background: quantity == 0
                            ? Colors.black54
                            : AppColors.terracotta,
                      ),
                    ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Material(
                      color: Colors.white.withValues(alpha: 0.9),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: onToggleFavourite,
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(
                            isFavourite
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: 18,
                            color: isFavourite
                                ? Colors.red.shade600
                                : AppColors.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    category,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.sage,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    product['name']?.toString() ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    artisan,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    formatRupees(price),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.terracotta,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProductDetailPage extends StatelessWidget {
  final Map<String, dynamic> product;

  const ProductDetailPage({super.key, required this.product});

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.maybeOf(context);
    final id = (product['id'] as num).toInt();
    final photoUrl = productPhotoUrl(product);
    final price = (product['price_paise'] as num) / 100;
    final quantity = (product['quantity'] as num).toInt();
    final description = (product['description']?.toString() ?? '').trim();
    final artisanRaw = product['artisan']?.toString().trim() ?? '';
    final artisan = artisanRaw.isEmpty ? 'Artisan Studio' : artisanRaw;
    final categoryRaw = product['category']?.toString().trim() ?? '';
    final category = categoryRaw.isEmpty ? 'Handcrafted' : categoryRaw;
    final isFav = appState?.isFavourite(id) ?? false;

    return Scaffold(
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: AppColors.sand)),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: quantity == 0
                      ? null
                      : () {
                          appState?.addToCart(product);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: const Text('Added to cart'),
                              action: SnackBarAction(
                                label: 'View cart',
                                textColor: AppColors.clay,
                                onPressed: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => const CartPage(),
                                    ),
                                  );
                                },
                              ),
                            ),
                          );
                        },
                  icon: const Icon(Icons.add_shopping_cart_rounded),
                  label: const Text(
                    'Add to cart',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: quantity == 0
                      ? null
                      : () async {
                          final placed = await showCheckoutSheet(
                            context,
                            items: [CartItem(product: product, quantity: 1)],
                          );
                          if (placed && context.mounted) {
                            Navigator.of(context).pushReplacement(
                              MaterialPageRoute(
                                builder: (_) => const OrdersPage(),
                              ),
                            );
                          }
                        },
                  icon: const Icon(Icons.flash_on_rounded),
                  label: const Text(
                    'Buy now',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 340,
            pinned: true,
            backgroundColor: AppColors.cream,
            leading: Padding(
              padding: const EdgeInsets.all(8),
              child: CircleAvatar(
                backgroundColor: Colors.white,
                child: IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: const Icon(Icons.arrow_back_rounded, size: 20),
                  color: AppColors.ink,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
            ),
            actions: [
              if (appState != null)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: CircleAvatar(
                    backgroundColor: Colors.white,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      tooltip: isFav ? 'Remove from saved' : 'Save craft',
                      icon: Icon(
                        isFav
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 20,
                        color: isFav ? Colors.red.shade600 : AppColors.ink,
                      ),
                      onPressed: () async {
                        final ok = await ensureSignedIn(
                          context,
                          reason: 'Sign in to save favourite crafts.',
                        );
                        if (!ok || !context.mounted) return;
                        try {
                          await appState.toggleFavourite(id);
                        } catch (error) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                error
                                    .toString()
                                    .replaceFirst('Exception: ', ''),
                              ),
                            ),
                          );
                        }
                      },
                    ),
                  ),
                ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Hero(
                tag: 'catalog-$id',
                child: ProductImage(url: photoUrl, iconSize: 80),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StatusChip(
                    label: category,
                    icon: Icons.category_outlined,
                    color: AppColors.sage,
                    background: AppColors.sageLight,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    product['name']?.toString() ?? '',
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const CircleAvatar(
                        radius: 12,
                        backgroundColor: AppColors.sand,
                        child: Icon(
                          Icons.person_rounded,
                          size: 14,
                          color: AppColors.terracotta,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'by $artisan',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    formatRupees(price),
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: AppColors.terracotta,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _InfoTile(
                          icon: Icons.layers_outlined,
                          label: 'Material',
                          value: product['material']?.toString() ?? '',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _InfoTile(
                          icon: Icons.inventory_2_outlined,
                          label: 'Availability',
                          value: quantity == 0
                              ? 'Sold out'
                              : '$quantity in stock',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'About this piece',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    description.isEmpty
                        ? 'A handcrafted artisan product.'
                        : description,
                    style: const TextStyle(
                      color: AppColors.muted,
                      height: 1.5,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.sand),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.terracotta, size: 20),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
