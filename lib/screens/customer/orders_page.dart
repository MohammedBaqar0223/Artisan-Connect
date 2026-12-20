import 'package:flutter/material.dart';
import 'package:artesian/models/order.dart';
import 'package:artesian/services/product_service.dart';
import 'package:artesian/theme/app_theme.dart';
import 'package:artesian/widgets/common.dart';

class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  late Future<List<MarketplaceOrder>> _ordersFuture;
  final Set<int> _updating = {};

  @override
  void initState() {
    super.initState();
    _ordersFuture = fetchBuyerOrders();
  }

  void _refresh() {
    setState(() {
      _ordersFuture = fetchBuyerOrders();
    });
  }

  Future<void> _cancelOrder(int orderId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel order?'),
        content: const Text(
          'This will cancel your pending order and return the items to stock.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep order'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel order'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _updating.add(orderId));
    try {
      await updateOrderStatus(orderId: orderId, status: 'cancelled');
      if (!mounted) return;
      _refresh();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Order #$orderId cancelled')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) setState(() => _updating.remove(orderId));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Orders'),
        actions: [
          IconButton(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh orders',
          ),
        ],
      ),
      body: FutureBuilder<List<MarketplaceOrder>>(
        future: _ordersFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ErrorState(
              title: 'Could not load your orders',
              error: snapshot.error,
              onRetry: _refresh,
            );
          }
          final orders = snapshot.data ?? const [];
          if (orders.isEmpty) {
            return const EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No orders yet',
              message:
                  'Orders you place in the marketplace will appear here with live status updates.',
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              _refresh();
              await _ordersFuture.catchError((_) => <MarketplaceOrder>[]);
            },
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: orders.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final order = orders[index];
                final busy = _updating.contains(order.id);
                return OrderCard(
                  order: order,
                  trailingActions: order.status == 'pending'
                      ? [
                          OutlinedButton.icon(
                            onPressed: busy
                                ? null
                                : () => _cancelOrder(order.id),
                            icon: const Icon(Icons.close_rounded, size: 16),
                            label: Text(busy ? 'Cancelling…' : 'Cancel order'),
                          ),
                        ]
                      : const [],
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class OrderCard extends StatelessWidget {
  final MarketplaceOrder order;
  final List<Widget> trailingActions;
  final bool showBuyerContact;

  const OrderCard({
    super.key,
    required this.order,
    this.trailingActions = const [],
    this.showBuyerContact = false,
  });

  (String label, IconData icon, Color fg, Color bg) _statusStyle() {
    switch (order.status) {
      case 'confirmed':
        return (
          'Confirmed',
          Icons.thumb_up_alt_outlined,
          AppColors.terracottaDark,
          AppColors.sand,
        );
      case 'shipped':
        return (
          order.fulfilmentType == 'pickup' ? 'Ready for pickup' : 'Shipped',
          Icons.local_shipping_outlined,
          Colors.indigo.shade700,
          Colors.indigo.shade50,
        );
      case 'delivered':
        return (
          'Delivered',
          Icons.check_circle_rounded,
          AppColors.sage,
          AppColors.sageLight,
        );
      case 'cancelled':
        return (
          'Cancelled',
          Icons.cancel_outlined,
          Colors.red.shade700,
          Colors.red.shade50,
        );
      default:
        return (
          'Pending',
          Icons.schedule_rounded,
          Colors.amber.shade900,
          Colors.amber.shade50,
        );
    }
  }

  String _paymentLabel() {
    switch (order.paymentMethod) {
      case 'upi_on_delivery':
        return 'UPI on Delivery';
      case 'pay_on_pickup':
        return 'Pay on Pickup';
      default:
        return 'Cash on Delivery';
    }
  }

  @override
  Widget build(BuildContext context) {
    final (label, icon, fg, bg) = _statusStyle();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Order #${order.id}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const Spacer(),
                StatusChip(
                  label: label,
                  icon: icon,
                  color: fg,
                  background: bg,
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final item in order.items) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: ProductImage(
                        url: productPhotoUrl({'photo_path': item.photoPath}),
                        width: 48,
                        height: 48,
                        iconSize: 22,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.productName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            'Qty ${item.quantity} × ${formatRupees(item.unitPricePaise / 100)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      formatRupees(
                        (item.unitPricePaise * item.quantity) / 100,
                      ),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ],
            const Divider(height: 16),
            Row(
              children: [
                Icon(
                  order.fulfilmentType == 'pickup'
                      ? Icons.store_outlined
                      : Icons.local_shipping_outlined,
                  size: 16,
                  color: AppColors.muted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    order.fulfilmentType == 'pickup'
                        ? 'Local pickup • ${_paymentLabel()}'
                        : '${order.deliveryAddress} • ${_paymentLabel()}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                    ),
                  ),
                ),
              ],
            ),
            if (showBuyerContact) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(
                    Icons.person_outline_rounded,
                    size: 16,
                    color: AppColors.muted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${order.buyerName} (${order.buyerPhone})',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Total',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  formatRupees(order.totalPaise / 100),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.terracotta,
                  ),
                ),
              ],
            ),
            if (trailingActions.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: trailingActions),
            ],
          ],
        ),
      ),
    );
  }
}
