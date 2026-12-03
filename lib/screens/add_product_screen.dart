import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../models/product_model.dart';
import '../providers/auth_provider.dart';
import '../providers/locale_provider.dart';
import '../services/cloudinary_service.dart';
import '../services/product_service.dart';
import '../theme/app_theme.dart';

/// Formulario bilingüe para que un vendedor suba fotos a Cloudinary y publique productos en Firestore.
class AddProductScreen extends StatefulWidget {
  const AddProductScreen({super.key});

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  // Llave del formulario para ejecutar validaciones de nombre, descripción, precio y stock.
  final _formKey = GlobalKey<FormState>();
  // Controladores de texto para capturar los datos escritos por el vendedor.
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _priceController = TextEditingController();
  final _stockController = TextEditingController(text: '10');

  // Servicios de nube (Cloudinary para la foto y Firestore para los metadatos) y selector de galería.
  final _cloudinaryService = CloudinaryService();
  final _productService = ProductService();
  final _picker = ImagePicker();

  // Archivo seleccionado desde galería o explorador de archivos.
  XFile? _pickedImage;
  // Bytes en memoria de la foto elegida (permite previsualizar con `Image.memory` tanto en Web como en Android).
  Uint8List? _imageBytes;
  // Categoría seleccionada actualmente en los `ChoiceChip`.
  String _selectedCategory = 'ropa';
  // Catálogo canónico de tallas en orden estricto de menor a mayor + Oversize.
  final List<String> _availableSizes = ['S', 'M', 'L', 'XL', 'Oversize'];
  // Conjunto de tallas marcadas como disponibles para esta prenda.
  final Set<String> _selectedSizes = {'S', 'M', 'L', 'XL', 'Oversize'};
  // Si es `true`, el producto aparecerá en la pestaña Exclusivos con vigencia de 72 horas.
  bool _isDrop = false;
  // Bandera informativa para indicar si el artículo admite personalización.
  bool _isCustomizable = false;
  // Bloquea el botón de envío y muestra un spinner mientras sube la imagen y guarda en Firestore.
  bool _isSubmitting = false;

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _priceController.dispose();
    _stockController.dispose();
    super.dispose();
  }

  /// Abre la galería y guarda tanto el XFile como sus bytes para previsualizar en Web y Móvil.
  Future<void> _pickImage() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (file == null) return;

    final bytes = await file.readAsBytes();
    setState(() {
      _pickedImage = file;
      _imageBytes = bytes;
    });
  }

  /// Valida el formulario, sube la foto a Cloudinary y crea el documento en Firestore.
  Future<void> _publishProduct() async {
    final loc = context.read<LocaleProvider>();
    if (!_formKey.currentState!.validate()) return;

    if (_pickedImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.t('photo_required_msg'))),
      );
      return;
    }

    if (_selectedCategory == 'ropa' && _selectedSizes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.t('min_one_size_msg'))),
      );
      return;
    }

    final user = context.read<AuthProvider>().user;
    if (user == null) return;

    setState(() => _isSubmitting = true);

    try {
      // 1. Subir imagen a Cloudinary en la carpeta de su categoría
      final imageUrl = await _cloudinaryService.uploadXFile(
        _pickedImage!,
        category: _selectedCategory,
      );

      // 2. Guardar producto en Firestore
      final product = ProductModel(
        id: '',
        sellerId: user.uid,
        storeName: user.storeName ?? user.name,
        title: _titleController.text.trim(),
        description: _descController.text.trim(),
        price: double.parse(_priceController.text.trim()),
        category: _selectedCategory,
        imageUrl: imageUrl,
        stock: int.parse(_stockController.text.trim()),
        // Guarda las tallas respetando siempre el orden de chica a extragrande + Oversize
        sizes: _selectedCategory == 'ropa'
            ? _availableSizes.where(_selectedSizes.contains).toList()
            : [],
        isDrop: _isDrop,
        dropEndTime:
            _isDrop ? DateTime.now().add(const Duration(days: 3)) : null,
        isCustomizable: _isCustomizable,
        createdAt: DateTime.now(),
      );

      await _productService.createProduct(product);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(loc.t('product_published_msg'))),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocaleProvider>();

    return Scaffold(
      appBar: AppBar(title: Text(loc.t('new_product_title'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Selector de fotografía
              GestureDetector(
                onTap: _isSubmitting ? null : _pickImage,
                child: Container(
                  height: 220,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _imageBytes != null
                      ? Image.memory(_imageBytes!, fit: BoxFit.cover)
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.add_photo_alternate_outlined,
                              size: 40,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              loc.t('tap_upload_photo'),
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _titleController,
                decoration: InputDecoration(
                  hintText: loc.t('product_name_hint'),
                ),
                validator: (v) => v == null || v.trim().isEmpty
                    ? loc.t('name_required')
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _descController,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: loc.t('product_desc_hint'),
                ),
                validator: (v) => v == null || v.trim().isEmpty
                    ? loc.t('desc_required')
                    : null,
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _priceController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        hintText: loc.t('price_mxn_hint'),
                      ),
                      validator: (v) {
                        if (v == null || double.tryParse(v) == null) {
                          return loc.t('invalid_price');
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _stockController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        hintText: loc.t('stock_hint'),
                      ),
                      validator: (v) {
                        if (v == null || int.tryParse(v) == null) {
                          return loc.t('invalid_stock');
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                loc.t('category_label'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  {'id': 'ropa', 'label': loc.t('cat_clothing')},
                  {'id': 'tecnologia', 'label': loc.t('cat_tech')},
                  {'id': 'videojuegos', 'label': loc.t('cat_gaming')},
                  {'id': 'juguetes', 'label': loc.t('cat_toys')},
                  {'id': 'joyeria', 'label': loc.t('cat_jewelry')},
                  {'id': 'accesorios', 'label': loc.t('cat_accessories')},
                ].map((cat) {
                  final id = cat['id']!;
                  final isSelected = _selectedCategory == id;
                  return ChoiceChip(
                    label: Text(cat['label']!),
                    selected: isSelected,
                    selectedColor: AppColors.primary,
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                    onSelected: (_) => setState(() => _selectedCategory = id),
                  );
                }).toList(),
              ),
              if (_selectedCategory == 'ropa') ...[
                const SizedBox(height: 20),
                Text(
                  loc.t('available_sizes_label'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  children: _availableSizes.map((size) {
                    final isSelected = _selectedSizes.contains(size);
                    return FilterChip(
                      label: Text(size),
                      selected: isSelected,
                      selectedColor: AppColors.primary,
                      checkmarkColor: Colors.white,
                      labelStyle: TextStyle(
                        color:
                            isSelected ? Colors.white : AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                      onSelected: (val) {
                        setState(() {
                          val
                              ? _selectedSizes.add(size)
                              : _selectedSizes.remove(size);
                        });
                      },
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 16),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(loc.t('publish_as_drop')),
                subtitle: Text(loc.t('publish_as_drop_sub')),
                activeThumbColor: AppColors.dropAccent,
                value: _isDrop,
                onChanged: (val) => setState(() => _isDrop = val),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(loc.t('enable_custom_lab')),
                subtitle: Text(loc.t('enable_custom_lab_sub')),
                activeThumbColor: AppColors.aiAccent,
                value: _isCustomizable,
                onChanged: (val) => setState(() => _isCustomizable = val),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _isSubmitting ? null : _publishProduct,
                child: _isSubmitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(loc.t('publish_btn')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
