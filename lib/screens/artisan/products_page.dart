import 'package:flutter/material.dart';
import 'package:artesian/models/order.dart';
import 'package:artesian/screens/artisan/add_product_page.dart';
import 'package:artesian/screens/customer/orders_page.dart';
import 'package:artesian/services/product_service.dart';
import 'package:artesian/state/app_state.dart';
import 'package:artesian/theme/app_theme.dart';
import 'package:artesian/widgets/common.dart';

class ProductsPage extends StatefulWidget {
  const ProductsPage({super.key});

  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  late Future<List<dynamic>> _productsFuture;
  late Future<List<MarketplaceOrder>> _ordersFuture;

  final Set<int> _busyProductIds = {};
  final Set<int> _busyOrderIds = {};
  int _tabIndex = 0; // 0 = My Listings, 1 = Incoming Orders
  bool _loadedOnce = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loadedOnce) {
      _loadedOnce = true;
      _loadAll();
    }
  }

  void _loadAll() {
    final signedIn = AppStateScope.maybeOf(context)?.isSignedIn ?? false;
    _productsFuture = fetchProducts(mine: signedIn);
    _ordersFuture = signedIn
        ? fetchSellerOrders()
        : Future.value(<MarketplaceOrder>[]);
  }

  void refreshAll() {
    setState(_loadAll);
  }

  Future<void> _openEditor([Map<String, dynamic>? product]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => AddProductPage(product: product)),
    );
    if (!mounted) return;
    if (saved == true) {
      refreshAll();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(product == null ? 'Product saved' : 'Changes saved'),
        ),
      );
    }
  }

  Future<void> _togglePublish(int id, bool currentlyPublished) async {
    setState(() => _busyProductIds.add(id));
    try {
      if (currentlyPublished) {
        await unpublishProduct(id);
      } else {
        await publishProduct(id);
      }
      if (!mounted) return;
      refreshAll();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            currentlyPublished
                ? 'Moved back to drafts'
                : 'Published to marketplace',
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
    } finally {
      if (mounted) setState(() => _busyProductIds.remove(id));
    }
  }

  Future<void> _confirmDelete(Map<String, dynamic> product) async {
    final id = (product['id'] as num).toInt();
    final name = product['name']?.toString() ?? 'this product';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove listing?'),
        content: Text('Delete "$name" from your market? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade600),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busyProductIds.add(id));
    try {
      await deleteProduct(id);
      if (!mounted) return;
      refreshAll();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Removed "$name"')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) setState(() => _busyProductIds.remove(id));
    }
  }

  Future<void> _setOrderStatus(int orderId, String nextStatus) async {
    setState(() => _busyOrderIds.add(orderId));
    try {
      await updateOrderStatus(orderId: orderId, status: nextStatus);
      if (!mounted) return;
      refreshAll();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Order #$orderId marked as $nextStatus')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) setState(() => _busyOrderIds.remove(orderId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AppStateScope.maybeOf(context)?.user;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Market'),
        actions: [
          IconButton(
            onPressed: refreshAll,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
          ),
        ],
      ),
      floatingActionButton: _tabIndex == 0
          ? FloatingActionButton.extended(
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                'Add product',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              onPressed: () => _openEditor(),
            )
          : null,
      body: SafeArea(
        child: FutureBuilder<List<dynamic>>(
          future: _productsFuture,
          builder: (context, prodSnap) {
            return FutureBuilder<List<MarketplaceOrder>>(
              future: _ordersFuture,
              builder: (context, orderSnap) {
                final productsLoading =
                    prodSnap.connectionState != ConnectionState.done;
                final ordersLoading =
                    orderSnap.connectionState != ConnectionState.done;
                final products = prodSnap.data ?? const [];
                final orders = orderSnap.data ?? const [];
                final activeOrders = orders
                    .where(
                      (o) => o.status != 'delivered' && o.status != 'cancelled',
                    )
                    .length;

                return RefreshIndicator(
                  onRefresh: () async {
                    refreshAll();
                    await Future.wait([
                      _productsFuture.catchError((_) => <dynamic>[]),
                      _ordersFuture.catchError((_) => <MarketplaceOrder>[]),
                    ]);
                  },
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: _buildHeader(
                          userName: user?.name ?? 'Artisan Studio',
                          products: products,
                          activeOrders: activeOrders,
                          hideStats: productsLoading || prodSnap.hasError,
                        ),
                      ),
                      if (_tabIndex == 0)
                        ..._buildListingsSlivers(
                          productsLoading,
                          prodSnap.hasError,
                          prodSnap.error,
                          products,
                        )
                      else
                        ..._buildOrdersSlivers(
                          ordersLoading,
                          orderSnap.hasError,
                          orderSnap.error,
                          orders,
                        ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  List<Widget> _buildListingsSlivers(
    bool loading,
    bool hasError,
    Object? error,
    List<dynamic> products,
  ) {
    if (loading) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (hasError) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: ErrorState(
            title: 'Could not load your listings',
            error: 'Backend: $backendUrl\n$error',
            onRetry: refreshAll,
          ),
        ),
      ];
    }
    if (products.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyState(
            icon: Icons.inventory_2_outlined,
            title: 'No products listed yet',
            message:
                'Add your first handcrafted piece with photos and publish it to the shared marketplace.',
            action: FilledButton.icon(
              onPressed: () => _openEditor(),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add your first product'),
            ),
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
        sliver: SliverList.separated(
          itemCount: products.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) => _buildProductCard(products[index]),
        ),
      ),
    ];
  }

  List<Widget> _buildOrdersSlivers(
    bool loading,
    bool hasError,
    Object? error,
    List<MarketplaceOrder> orders,
  ) {
    if (loading) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (hasError) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: ErrorState(
            title: 'Could not load incoming orders',
            error: error,
            onRetry: refreshAll,
          ),
        ),
      ];
    }
    if (orders.isEmpty) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyState(
            icon: Icons.local_shipping_outlined,
            title: 'No incoming orders yet',
            message:
                'When buyers purchase your published crafts, their orders will appear here.',
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        sliver: SliverList.separated(
          itemCount: orders.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final order = orders[index];
            final busy = _busyOrderIds.contains(order.id);
            final actions = <Widget>[];

            if (order.status == 'pending') {
              actions.add(
                FilledButton.tonalIcon(
                  onPressed: busy
                      ? null
                      : () => _setOrderStatus(order.id, 'confirmed'),
                  icon: const Icon(Icons.thumb_up_alt_outlined, size: 16),
                  label: const Text('Confirm'),
                ),
              );
              actions.add(
                OutlinedButton(
                  onPressed: busy
                      ? null
                      : () => _setOrderStatus(order.id, 'cancelled'),
                  child: const Text('Cancel'),
                ),
              );
            } else if (order.status == 'confirmed') {
              actions.add(
                FilledButton.tonalIcon(
                  onPressed: busy
                      ? null
                      : () => _setOrderStatus(order.id, 'shipped'),
                  icon: const Icon(Icons.local_shipping_outlined, size: 16),
                  label: Text(
                    order.fulfilmentType == 'pickup'
                        ? 'Ready for pickup'
                        : 'Mark shipped',
                  ),
                ),
              );
              actions.add(
                OutlinedButton(
                  onPressed: busy
                      ? null
                      : () => _setOrderStatus(order.id, 'cancelled'),
                  child: const Text('Cancel'),
                ),
              );
            } else if (order.status == 'shipped') {
              actions.add(
                FilledButton.icon(
                  onPressed: busy
                      ? null
                      : () => _setOrderStatus(order.id, 'delivered'),
                  icon: const Icon(Icons.check_circle_outline, size: 16),
                  label: const Text('Mark delivered'),
                ),
              );
            }

            return OrderCard(
              order: order,
              showBuyerContact: true,
              trailingActions: actions,
            );
          },
        ),
      ),
    ];
  }

  Widget _buildHeader({
    required String userName,
    required List<dynamic> products,
    required int activeOrders,
    required bool hideStats,
  }) {
    final published = products
        .where((p) => p['published'] == 1 || p['published'] == true)
        .length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Welcome, $userName — list and manage your handmade crafts.',
            style: const TextStyle(color: AppColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: AppColors.heroGradient,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: AppColors.terracotta.withValues(alpha: 0.25),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              children: [
                _stat('Listings', hideStats ? '–' : '${products.length}'),
                Container(width: 1, height: 36, color: Colors.white24),
                _stat('Live', hideStats ? '–' : '$published'),
                Container(width: 1, height: 36, color: Colors.white24),
                _stat(
                  'Drafts',
                  hideStats ? '–' : '${products.length - published}',
                ),
                Container(width: 1, height: 36, color: Colors.white24),
                _stat('Orders', hideStats ? '–' : '$activeOrders'),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              segments: [
                const ButtonSegment(
                  value: 0,
                  icon: Icon(Icons.inventory_2_outlined),
                  label: Text('My Listings'),
                ),
                ButtonSegment(
                  value: 1,
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: Text(
                    activeOrders > 0
                        ? 'Orders ($activeOrders)'
                        : 'Incoming Orders',
                  ),
                ),
              ],
              selected: {_tabIndex},
              onSelectionChanged: (selection) {
                setState(() => _tabIndex = selection.first);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(String label, String value) => Expanded(
    child: Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
      ],
    ),
  );

  Widget _buildProductCard(dynamic product) {
    final productMap = Map<String, dynamic>.from(product as Map);
    final id = (productMap['id'] as num).toInt();
    final price = (productMap['price_paise'] as num) / 100;
    final quantity = (productMap['quantity'] as num).toInt();
    final photoUrl = productPhotoUrl(productMap);
    final published =
        productMap['published'] == 1 || productMap['published'] == true;
    final busy = _busyProductIds.contains(id);
    final category = productMap['category']?.toString().trim() ?? 'Handcrafted';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: busy ? null : () => _openEditor(productMap),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Hero(
                tag: 'product-$id',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: ProductImage(url: photoUrl, width: 88, height: 88),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            productMap['name']?.toString() ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Edit listing',
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: const Icon(
                            Icons.edit_outlined,
                            size: 18,
                            color: AppColors.muted,
                          ),
                          onPressed: busy ? null : () => _openEditor(productMap),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'Delete listing',
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: Colors.red.shade400,
                          ),
                          onPressed: busy
                              ? null
                              : () => _confirmDelete(productMap),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$category • ${productMap['material']?.toString() ?? ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text(
                          formatRupees(price),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: AppColors.terracotta,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            quantity == 0 ? 'Out of stock' : '$quantity in stock',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: quantity == 0
                                  ? Colors.red.shade400
                                  : AppColors.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (published)
                          const StatusChip(
                            label: 'Live',
                            icon: Icons.check_circle_rounded,
                            color: AppColors.sage,
                            background: AppColors.sageLight,
                          )
                        else
                          const StatusChip(
                            label: 'Draft',
                            icon: Icons.edit_note_rounded,
                            color: AppColors.muted,
                            background: AppColors.sand,
                          ),
                        SizedBox(
                          height: 32,
                          child: FilledButton.tonalIcon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 32),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              textStyle: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: busy
                                ? null
                                : () => _togglePublish(id, published),
                            icon: busy
                                ? const SizedBox(
                                    width: 12,
                                    height: 12,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Icon(
                                    published
                                        ? Icons.visibility_off_outlined
                                        : Icons.rocket_launch_rounded,
                                    size: 14,
                                  ),
                            label: Text(
                              busy
                                  ? 'Updating…'
                                  : (published ? 'Unpublish' : 'Publish'),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
