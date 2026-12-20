import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:artesian/models/order.dart';
import 'package:artesian/models/product.dart';
import 'package:artesian/services/product_service.dart';
import 'package:artesian/theme/app_theme.dart';
import 'package:artesian/widgets/common.dart';

class PricingAssistantPage extends StatefulWidget {
  final String initialName;
  final String initialCategory;
  final String initialMaterial;
  final String initialDescription;
  final bool allowApply;

  const PricingAssistantPage({
    super.key,
    this.initialName = '',
    this.initialCategory = '',
    this.initialMaterial = '',
    this.initialDescription = '',
    this.allowApply = false,
  });

  @override
  State<PricingAssistantPage> createState() => _PricingAssistantPageState();
}

class _PricingAssistantPageState extends State<PricingAssistantPage> {
  final materialCostController = TextEditingController(text: '100');
  final labourCostController = TextEditingController(text: '80');
  final packagingCostController = TextEditingController(text: '20');
  final overheadCostController = TextEditingController(text: '30');
  final hoursController = TextEditingController(text: '');

  static const marginRate = 0.35;
  static const _maxCost = 10000000.0;

  late String _category;
  double directCost = 0;
  double suggestedPrice = 0;
  double minPrice = 0;
  double maxPrice = 0;
  num marginPercent = 35;
  String explanation = '';
  String disclaimer =
      'This is a starting suggestion only — not an appraisal or guaranteed sale price. You stay in control of your final price.';
  bool _loadingAi = false;
  bool _syncedWithBackend = false;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _category = widget.initialCategory;
    _recomputeLocal();
    for (final c in _controllers) {
      c.addListener(_onInputChanged);
    }
    _scheduleBackendSuggestion();
  }

  List<TextEditingController> get _controllers => [
    materialCostController,
    labourCostController,
    packagingCostController,
    overheadCostController,
    hoursController,
  ];

  @override
  void dispose() {
    _debounce?.cancel();
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  double _parseCost(TextEditingController controller, {double max = _maxCost}) {
    final parsed = double.tryParse(controller.text.trim());
    if (parsed == null || !parsed.isFinite || parsed < 0) return 0;
    return parsed > max ? max : parsed;
  }

  void _recomputeLocal() {
    final material = _parseCost(materialCostController);
    final labour = _parseCost(labourCostController);
    final packaging = _parseCost(packagingCostController);
    final overhead = _parseCost(overheadCostController);

    directCost = material + labour + packaging + overhead;
    suggestedPrice = directCost * (1 + marginRate);
    minPrice = directCost * 1.20;
    maxPrice = directCost * 1.50;
    marginPercent = 35;
    _syncedWithBackend = false;

    explanation =
        'Base cost is ${formatRupees(directCost)}. '
        'The assistant adds a 35% artisan margin for a fair suggested '
        'retail price of ${formatRupees(suggestedPrice)}.';
  }

  void _onInputChanged() {
    _recomputeLocal();
    setState(() {});
    _scheduleBackendSuggestion();
  }

  void _scheduleBackendSuggestion() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), _fetchAiSuggestion);
  }

  Future<void> _fetchAiSuggestion() async {
    if (!mounted) return;
    setState(() => _loadingAi = true);
    try {
      final PricingSuggestion result = await fetchPricingSuggestion(
        materialCost: _parseCost(materialCostController),
        labourCost: _parseCost(labourCostController),
        packagingCost: _parseCost(packagingCostController),
        overheadCost: _parseCost(overheadCostController),
        name: widget.initialName,
        category: _category,
        material: widget.initialMaterial,
        description: widget.initialDescription,
        hoursSpent: _parseCost(hoursController, max: 500),
      );
      if (!mounted) return;
      setState(() {
        directCost = result.directCost;
        suggestedPrice = result.suggestedPrice;
        minPrice = result.minPrice;
        maxPrice = result.maxPrice;
        marginPercent = result.marginPercent;
        explanation = result.explanation;
        disclaimer = result.disclaimer;
        _syncedWithBackend = true;
      });
    } catch (_) {
      // Gracefully keep local calculation when backend is unreachable
    } finally {
      if (mounted) setState(() => _loadingAi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pricing assistant'),
        actions: [
          IconButton(
            tooltip: 'Recalculate with AI backend',
            onPressed: _loadingAi ? null : _fetchAiSuggestion,
            icon: _loadingAi
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.auto_awesome_rounded),
          ),
        ],
      ),
      bottomNavigationBar: widget.allowApply
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  onPressed: suggestedPrice <= 0
                      ? null
                      : () => Navigator.of(context).pop(suggestedPrice),
                  icon: const Icon(Icons.check_rounded),
                  label: Text(
                    'Use ${formatRupees(suggestedPrice)} as my price',
                  ),
                ),
              ),
            )
          : null,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: AppColors.heroGradient,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.auto_awesome_rounded,
                        color: Colors.white70,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          'Suggested price',
                          style: TextStyle(color: Colors.white70),
                        ),
                      ),
                      if (_syncedWithBackend)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'AI synced',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: suggestedPrice),
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) => Text(
                      formatRupees(value),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 40,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1,
                      ),
                    ),
                  ),
                  if (maxPrice > 0) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Fair range: ${formatRupees(minPrice)} – ${formatRupees(maxPrice)}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _pill('Cost', formatRupees(directCost)),
                      _pill(
                        'Margin $marginPercent%',
                        formatRupees(
                          (suggestedPrice - directCost).clamp(0, double.infinity),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SectionCard(
              icon: Icons.category_outlined,
              title: 'Craft context (optional)',
              children: [
                DropdownButtonFormField<String>(
                  initialValue: kProductCategories.contains(_category)
                      ? _category
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    hintText: 'Choose craft category',
                    prefixIcon: Icon(Icons.palette_outlined),
                  ),
                  items: [
                    for (final cat in kProductCategories)
                      DropdownMenuItem(value: cat, child: Text(cat)),
                  ],
                  onChanged: (value) {
                    setState(() => _category = value ?? '');
                    _scheduleBackendSuggestion();
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: hoursController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Hours spent crafting',
                    hintText: 'e.g. 2.5',
                    prefixIcon: Icon(Icons.schedule_outlined),
                    suffixText: 'hrs',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SectionCard(
              icon: Icons.receipt_long_outlined,
              title: 'Your costs',
              children: [
                _PricingField(
                  label: 'Material cost',
                  icon: Icons.layers_outlined,
                  controller: materialCostController,
                ),
                const SizedBox(height: 12),
                _PricingField(
                  label: 'Labour cost',
                  icon: Icons.handyman_outlined,
                  controller: labourCostController,
                ),
                const SizedBox(height: 12),
                _PricingField(
                  label: 'Packaging cost',
                  icon: Icons.inventory_2_outlined,
                  controller: packagingCostController,
                ),
                const SizedBox(height: 12),
                _PricingField(
                  label: 'Overhead cost',
                  icon: Icons.bolt_outlined,
                  controller: overheadCostController,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.sageLight,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.lightbulb_outline,
                        color: AppColors.sage,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          explanation,
                          style: const TextStyle(height: 1.4),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    disclaimer,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                      height: 1.4,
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

  Widget _pill(String label, String value) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _PricingField extends StatelessWidget {
  final String label;
  final IconData icon;
  final TextEditingController controller;

  const _PricingField({
    required this.label,
    required this.icon,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
      ],
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        prefixText: '$rupee ',
      ),
    );
  }
}
