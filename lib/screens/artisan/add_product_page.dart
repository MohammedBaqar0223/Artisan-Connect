import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:artesian/models/product.dart';
import 'package:artesian/screens/artisan/pricing_assistant_page.dart';
import 'package:artesian/services/product_service.dart';
import 'package:artesian/state/app_state.dart';
import 'package:artesian/theme/app_theme.dart';
import 'package:artesian/widgets/common.dart';

class AddProductPage extends StatefulWidget {
  final Map<String, dynamic>? product;
  const AddProductPage({super.key, this.product});

  @override
  State<AddProductPage> createState() => _AddProductPageState();
}

class _AddProductPageState extends State<AddProductPage> {
  final formKey = GlobalKey<FormState>();
  final nameController = TextEditingController();
  final materialController = TextEditingController();
  final descriptionController = TextEditingController(text: '');
  final artisanController = TextEditingController(text: 'Artisan Studio');
  final priceController = TextEditingController();
  final quantityController = TextEditingController();

  String _selectedCategory = 'Handcrafted';
  XFile? selectedPhoto;
  Uint8List? selectedPhotoBytes;
  Map<String, dynamic>? _currentProduct;
  bool _hasSavedChanges = false;
  bool _initializedArtisanFromUser = false;

  bool saving = false;

  bool get isEditing => widget.product != null;

  @override
  void initState() {
    super.initState();

    final product = widget.product;
    if (product != null) {
      _currentProduct = Map<String, dynamic>.from(product);
      nameController.text = product['name']?.toString() ?? '';
      materialController.text = product['material']?.toString() ?? '';
      descriptionController.text = product['description']?.toString() ?? '';
      final artisan = product['artisan']?.toString().trim() ?? '';
      artisanController.text = artisan.isEmpty ? 'Artisan Studio' : artisan;
      final cat = product['category']?.toString().trim() ?? '';
      _selectedCategory = kProductCategories.contains(cat) ? cat : 'Handcrafted';

      final pricePaise = (product['price_paise'] as num).toInt();
      priceController.text =
          '${pricePaise ~/ 100}.'
          '${(pricePaise % 100).toString().padLeft(2, '0')}';

      quantityController.text = product['quantity'].toString();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!isEditing && !_initializedArtisanFromUser) {
      final user = AppStateScope.maybeOf(context)?.user;
      if (user != null && user.name.trim().isNotEmpty) {
        artisanController.text = user.name.trim();
      }
      _initializedArtisanFromUser = true;
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    materialController.dispose();
    descriptionController.dispose();
    artisanController.dispose();
    priceController.dispose();
    quantityController.dispose();
    super.dispose();
  }

  Future<void> _choosePhotoSource() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      useSafeArea: true,
      backgroundColor: AppColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.clay,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Add product photo',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    await pickPhoto(source);
  }

  Future<void> pickPhoto(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final image = await picker.pickImage(source: source, imageQuality: 85);
      if (image == null || !mounted) return;

      final bytes = await image.readAsBytes();
      if (!mounted) return;

      setState(() {
        selectedPhoto = image;
        selectedPhotoBytes = bytes;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not pick photo: $error')),
      );
    }
  }

  int _parsePricePaise() {
    final priceParts = priceController.text.trim().split('.');
    final rupees = int.parse(priceParts[0]);
    final paise = priceParts.length == 2
        ? int.parse(priceParts[1].padRight(2, '0'))
        : 0;
    return rupees * 100 + paise;
  }

  Future<void> _openPricingAssistant() async {
    final chosenPrice = await Navigator.of(context).push<double>(
      MaterialPageRoute(
        builder: (_) => PricingAssistantPage(
          initialName: nameController.text.trim(),
          initialCategory: _selectedCategory,
          initialMaterial: materialController.text.trim(),
          initialDescription: descriptionController.text.trim(),
          allowApply: true,
        ),
      ),
    );
    if (chosenPrice != null && mounted) {
      setState(() {
        priceController.text = chosenPrice.toStringAsFixed(2);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Applied suggested price ${formatRupees(chosenPrice)}'),
        ),
      );
    }
  }

  Future<void> _showPreviewSheet() async {
    FocusScope.of(context).unfocus();
    if (!formKey.currentState!.validate()) return;

    final price = _parsePricePaise() / 100;
    final qty = int.parse(quantityController.text.trim());
    final name = nameController.text.trim();
    final material = materialController.text.trim();
    final description = descriptionController.text.trim();
    final artisan = artisanController.text.trim().isEmpty
        ? 'Artisan Studio'
        : artisanController.text.trim();
    final existingUrl = _currentProduct == null
        ? ''
        : productPhotoUrl(_currentProduct!);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: SingleChildScrollView(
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
              const SizedBox(height: 12),
              const Text(
                'Listing preview',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              const Text(
                'This is how buyers will see your craft in the marketplace.',
                style: TextStyle(color: AppColors.muted, fontSize: 13),
              ),
              const SizedBox(height: 14),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (selectedPhotoBytes != null)
                      Image.memory(
                        selectedPhotoBytes!,
                        width: double.infinity,
                        height: 200,
                        fit: BoxFit.cover,
                      )
                    else
                      ProductImage(url: existingUrl, height: 200),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          StatusChip(
                            label: _selectedCategory,
                            icon: Icons.category_outlined,
                            color: AppColors.sage,
                            background: AppColors.sageLight,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            name,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'by $artisan • $material • $qty in stock',
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            formatRupees(price),
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: AppColors.terracotta,
                            ),
                          ),
                          if (description.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              description,
                              style: const TextStyle(
                                color: AppColors.muted,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        saveProduct(publishImmediately: false);
                      },
                      child: const Text('Save draft'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        saveProduct(publishImmediately: true);
                      },
                      icon: const Icon(Icons.rocket_launch_rounded, size: 18),
                      label: const Text('Publish now'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> saveProduct({bool? publishImmediately}) async {
    FocusScope.of(context).unfocus();
    if (!formKey.currentState!.validate()) return;

    setState(() {
      saving = true;
    });

    try {
      final name = nameController.text.trim();
      final material = materialController.text.trim();
      final description = descriptionController.text.trim();
      final artisan = artisanController.text.trim().isEmpty
          ? 'Artisan Studio'
          : artisanController.text.trim();
      final pricePaise = _parsePricePaise();
      final quantity = int.parse(quantityController.text.trim());

      Map<String, dynamic> savedProduct;
      if (_currentProduct == null) {
        savedProduct = await createProduct(
          name: name,
          material: material,
          category: _selectedCategory,
          pricePaise: pricePaise,
          quantity: quantity,
          description: description,
          artisan: artisan,
          publishImmediately: publishImmediately ?? false,
        );
      } else {
        savedProduct = await updateProduct(
          id: (_currentProduct!['id'] as num).toInt(),
          name: name,
          material: material,
          category: _selectedCategory,
          pricePaise: pricePaise,
          quantity: quantity,
          description: description,
          artisan: artisan,
          published: publishImmediately,
        );
      }

      _currentProduct = savedProduct;
      _hasSavedChanges = true;

      final productId = (savedProduct['id'] as num).toInt();
      if (selectedPhoto != null) {
        await uploadProductPhoto(productId: productId, photo: selectedPhoto!);
      }

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not save listing: ${error.toString().replaceFirst('Exception: ', '')}',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          saving = false;
        });
      }
    }
  }

  Widget _photoPicker() {
    final existingUrl = _currentProduct == null
        ? ''
        : productPhotoUrl(_currentProduct!);

    Widget content;
    if (selectedPhotoBytes != null) {
      content = Image.memory(
        selectedPhotoBytes!,
        width: double.infinity,
        height: 200,
        fit: BoxFit.cover,
      );
    } else if (existingUrl.isNotEmpty) {
      content = ProductImage(url: existingUrl, height: 200);
    } else {
      content = Container(
        height: 200,
        width: double.infinity,
        color: AppColors.sand.withValues(alpha: 0.5),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.add_photo_alternate_outlined,
              size: 44,
              color: AppColors.terracotta,
            ),
            SizedBox(height: 8),
            Text(
              'Tap to add or take a photo',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 2),
            Text(
              'Clear photos help buyers trust your craft',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ],
        ),
      );
    }

    final hasImage = selectedPhotoBytes != null || existingUrl.isNotEmpty;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: saving ? null : _choosePhotoSource,
        child: Stack(
          children: [
            content,
            if (hasImage)
              Positioned(
                right: 12,
                bottom: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.edit_rounded, color: Colors.white, size: 16),
                      SizedBox(width: 6),
                      Text(
                        'Change photo',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !saving && !_hasSavedChanges,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !saving && _hasSavedChanges) {
          Navigator.pop(context, true);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(isEditing ? 'Edit product' : 'New product'),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(
              children: [
                OutlinedButton.icon(
                  onPressed: saving ? null : _showPreviewSheet,
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  label: const Text('Preview'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: saving ? null : () => saveProduct(),
                    icon: saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_rounded),
                    label: Text(
                      saving
                          ? 'Saving…'
                          : (isEditing ? 'Save changes' : 'Add product'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        body: Form(
          key: formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _photoPicker(),
                const SizedBox(height: 16),
                SectionCard(
                  icon: Icons.label_outline_rounded,
                  title: 'Basic details',
                  children: [
                    TextFormField(
                      controller: nameController,
                      enabled: !saving,
                      maxLength: 120,
                      textInputAction: TextInputAction.next,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Product name *',
                        hintText: 'e.g. Hand-painted clay vase',
                        prefixIcon: Icon(Icons.shopping_bag_outlined),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Enter a product name';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedCategory,
                      decoration: const InputDecoration(
                        labelText: 'Category *',
                        prefixIcon: Icon(Icons.category_outlined),
                      ),
                      items: [
                        for (final cat in kProductCategories)
                          DropdownMenuItem(value: cat, child: Text(cat)),
                      ],
                      onChanged: saving
                          ? null
                          : (value) {
                              if (value != null) {
                                setState(() => _selectedCategory = value);
                              }
                            },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: materialController,
                      enabled: !saving,
                      maxLength: 100,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Material *',
                        hintText: 'e.g. Terracotta, Teak wood',
                        prefixIcon: Icon(Icons.layers_outlined),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Enter the material';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: artisanController,
                      enabled: !saving,
                      maxLength: 120,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Artisan / studio name',
                        hintText: 'Artisan Studio',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: descriptionController,
                      enabled: !saving,
                      maxLength: 500,
                      minLines: 3,
                      maxLines: 5,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        hintText: 'Tell buyers the story behind this piece…',
                        alignLabelWithHint: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SectionCard(
                  icon: Icons.sell_outlined,
                  title: 'Pricing & stock',
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: priceController,
                            enabled: !saving,
                            textInputAction: TextInputAction.next,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9.]'),
                              ),
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Price *',
                              prefixText: '$rupee ',
                              hintText: '450.00',
                            ),
                            validator: (value) {
                              final text = value?.trim() ?? '';
                              if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(text)) {
                                return 'Enter a valid price';
                              }

                              final price = double.tryParse(text);
                              if (price == null ||
                                  !price.isFinite ||
                                  price > 10000000) {
                                return 'Max ${rupee}1,00,00,000';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: quantityController,
                            enabled: !saving,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Quantity *',
                              hintText: '10',
                              suffixText: 'pcs',
                            ),
                            validator: (value) {
                              final quantity = int.tryParse(
                                value?.trim() ?? '',
                              );
                              if (quantity == null ||
                                  quantity < 0 ||
                                  quantity > 1000000) {
                                return '0 – 1,000,000';
                              }
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: saving ? null : _openPricingAssistant,
                      icon: const Icon(Icons.auto_awesome_rounded),
                      label: const Text('Not sure? Use the pricing assistant'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
