import 'package:flutter/material.dart';
import 'package:artesian/models/order.dart';
import 'package:artesian/screens/auth/auth_page.dart';
import 'package:artesian/screens/customer/orders_page.dart';
import 'package:artesian/services/product_service.dart';
import 'package:artesian/state/app_state.dart';
import 'package:artesian/theme/app_theme.dart';
import 'package:artesian/widgets/common.dart';

/// Opens a clean checkout modal for either cart items or a direct Buy Now item.
/// Returns true if an order was successfully placed.
Future<bool> showCheckoutSheet(
  BuildContext context, {
  required List<CartItem> items,
  bool clearCartOnSuccess = false,
}) async {
  final signedIn = await ensureSignedIn(
    context,
    reason: 'Sign in to place your order and track its status.',
  );
  if (!signedIn || !context.mounted) return false;

  final placed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.cream,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _CheckoutSheet(
      items: items,
      clearCartOnSuccess: clearCartOnSuccess,
    ),
  );
  return placed == true;
}

class CartPage extends StatelessWidget {
  const CartPage({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final items = appState.cartItems;
    final totalRupees = appState.cartTotalPaise / 100;

    return Scaffold(
      appBar: AppBar(
        title: Text('Your cart (${appState.cartCount})'),
        actions: [
          if (items.isNotEmpty)
            TextButton(
              onPressed: appState.clearCart,
              child: const Text('Clear'),
            ),
        ],
      ),
      bottomNavigationBar: items.isEmpty
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: AppColors.sand)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Order total',
                          style: TextStyle(
                            color: AppColors.muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          formatRupees(totalRupees),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: AppColors.terracotta,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () async {
                          final placed = await showCheckoutSheet(
                            context,
                            items: items,
                            clearCartOnSuccess: true,
                          );
                          if (placed && context.mounted) {
                            Navigator.of(context).pushReplacement(
                              MaterialPageRoute(
                                builder: (_) => const OrdersPage(),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.shopping_bag_outlined),
                        label: const Text('Proceed to checkout'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      body: items.isEmpty
          ? EmptyState(
              icon: Icons.shopping_cart_outlined,
              title: 'Your cart is empty',
              message:
                  'Explore handmade crafts on the home page and add items you love.',
              action: FilledButton.icon(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.explore_outlined),
                label: const Text('Browse marketplace'),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final item = items[index];
                final photoUrl = productPhotoUrl(item.product);
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: ProductImage(
                            url: photoUrl,
                            width: 76,
                            height: 76,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.product['name']?.toString() ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                formatRupees(item.unitPricePaise / 100),
                                style: const TextStyle(
                                  color: AppColors.terracotta,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  _QtyButton(
                                    icon: Icons.remove_rounded,
                                    onTap: () => appState.setCartQuantity(
                                      item.productId,
                                      item.quantity - 1,
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    child: Text(
                                      '${item.quantity}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  _QtyButton(
                                    icon: Icons.add_rounded,
                                    onTap: item.quantity >= item.availableStock
                                        ? null
                                        : () => appState.setCartQuantity(
                                            item.productId,
                                            item.quantity + 1,
                                          ),
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    tooltip: 'Remove item',
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      color: AppColors.muted,
                                    ),
                                    onPressed: () =>
                                        appState.removeFromCart(item.productId),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _QtyButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;

  const _QtyButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.sand,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(
            icon,
            size: 16,
            color: onTap == null ? AppColors.muted : AppColors.ink,
          ),
        ),
      ),
    );
  }
}

class _CheckoutSheet extends StatefulWidget {
  final List<CartItem> items;
  final bool clearCartOnSuccess;

  const _CheckoutSheet({
    required this.items,
    required this.clearCartOnSuccess,
  });

  @override
  State<_CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends State<_CheckoutSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();

  late List<CartItem> _items;
  String _fulfilment = 'delivery';
  String _payment = 'cash_on_delivery';
  bool _placing = false;

  @override
  void initState() {
    super.initState();
    _items = List<CartItem>.from(widget.items);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final user = AppStateScope.of(context).user;
    if (user != null) {
      if (_nameController.text.isEmpty) _nameController.text = user.name;
      if (_phoneController.text.isEmpty) _phoneController.text = user.phone;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  int get _totalPaise =>
      _items.fold(0, (sum, item) => sum + item.lineTotalPaise);

  Future<void> _confirmOrder() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() => _placing = true);
    try {
      final orders = await placeOrder(
        items: _items
            .map((e) => (productId: e.productId, quantity: e.quantity))
            .toList(),
        buyerName: _nameController.text.trim(),
        buyerPhone: _phoneController.text.trim(),
        fulfilmentType: _fulfilment,
        deliveryAddress: _fulfilment == 'delivery'
            ? _addressController.text.trim()
            : 'Local pickup arranged with artisan',
        paymentMethod: _payment,
      );

      if (!mounted) return;
      if (widget.clearCartOnSuccess) {
        AppStateScope.of(context).clearCart();
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            orders.length == 1
                ? 'Order #${orders.first.id} placed! Track it in My Orders.'
                : '${orders.length} orders placed! Track them in My Orders.',
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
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
              const SizedBox(height: 14),
              const Text(
                'Confirm your order',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      for (int i = 0; i < _items.length; i++) ...[
                        if (i > 0) const Divider(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _items[i].product['name']?.toString() ?? '',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${formatRupees(_items[i].unitPricePaise / 100)} × ${_items[i].quantity}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (_items.length == 1 && !widget.clearCartOnSuccess)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _QtyButton(
                                    icon: Icons.remove_rounded,
                                    onTap: _items[i].quantity <= 1
                                        ? null
                                        : () => setState(() {
                                            _items[i] = _items[i].copyWith(
                                              quantity: _items[i].quantity - 1,
                                            );
                                          }),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    child: Text(
                                      '${_items[i].quantity}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  _QtyButton(
                                    icon: Icons.add_rounded,
                                    onTap:
                                        _items[i].quantity >=
                                            _items[i].availableStock
                                        ? null
                                        : () => setState(() {
                                            _items[i] = _items[i].copyWith(
                                              quantity: _items[i].quantity + 1,
                                            );
                                          }),
                                  ),
                                ],
                              )
                            else
                              Text(
                                formatRupees(_items[i].lineTotalPaise / 100),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.terracotta,
                                ),
                              ),
                          ],
                        ),
                      ],
                      const Divider(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Total payable',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            formatRupees(_totalPaise / 100),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.terracotta,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'delivery',
                    icon: Icon(Icons.local_shipping_outlined),
                    label: Text('Delivery'),
                  ),
                  ButtonSegment(
                    value: 'pickup',
                    icon: Icon(Icons.store_outlined),
                    label: Text('Local pickup'),
                  ),
                ],
                selected: {_fulfilment},
                onSelectionChanged: _placing
                    ? null
                    : (selection) {
                        setState(() {
                          _fulfilment = selection.first;
                          _payment = _fulfilment == 'pickup'
                              ? 'pay_on_pickup'
                              : 'cash_on_delivery';
                        });
                      },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameController,
                enabled: !_placing,
                decoration: const InputDecoration(
                  labelText: 'Your name',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Enter your name'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _phoneController,
                enabled: !_placing,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Contact phone',
                  hintText: '+91 98765 43210',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                validator: (v) => (v == null || v.trim().length < 6)
                    ? 'Enter a valid phone number'
                    : null,
              ),
              if (_fulfilment == 'delivery') ...[
                const SizedBox(height: 10),
                TextFormField(
                  controller: _addressController,
                  enabled: !_placing,
                  minLines: 2,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Delivery address',
                    hintText: 'House / Street, Locality, City, PIN',
                    prefixIcon: Icon(Icons.location_on_outlined),
                  ),
                  validator: (v) {
                    if (_fulfilment == 'delivery' &&
                        (v == null || v.trim().length < 5)) {
                      return 'Enter your delivery address';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Cash on Delivery'),
                      selected: _payment == 'cash_on_delivery',
                      onSelected: (_) =>
                          setState(() => _payment = 'cash_on_delivery'),
                    ),
                    ChoiceChip(
                      label: const Text('UPI on Delivery'),
                      selected: _payment == 'upi_on_delivery',
                      onSelected: (_) =>
                          setState(() => _payment = 'upi_on_delivery'),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.sageLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.verified_user_outlined, color: AppColors.sage, size: 18),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'No upfront online charge — pay directly on delivery or pickup.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _placing ? null : _confirmOrder,
                icon: _placing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_rounded),
                label: Text(_placing ? 'Placing order…' : 'Place order'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
