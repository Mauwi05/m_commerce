import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../models/product_model.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/locale_provider.dart';
import '../services/cloudinary_service.dart';
import '../theme/app_theme.dart';
import '../widgets/logout_button.dart';
import 'cart_screen.dart';

/// Estudio de Diseño IA: permite generar estampados con IA o subir imágenes propias,
/// acomodarlos sobre una prenda interactiva, capturar el resultado y enviarlo al carrito.
class CustomLabScreen extends StatefulWidget {
  const CustomLabScreen({super.key});

  @override
  State<CustomLabScreen> createState() => _CustomLabScreenState();
}

class _CustomLabScreenState extends State<CustomLabScreen> {
  final _promptController = TextEditingController();
  final _picker = ImagePicker();
  final _cloudinaryService = CloudinaryService();
  final GlobalKey _canvasKey = GlobalKey(); // Llave para capturar el RepaintBoundary como imagen PNG

  Color _garmentColor = const Color(0xFF18181B);
  String _selectedSize = 'Oversize';
  double _printScale = 110;
  Offset _printOffset = Offset.zero;

  String? _aiImageUrl;
  Uint8List? _localImageBytes;
  bool _isGenerating = false;
  bool _isSaving = false;

  final List<Color> _garmentColors = const [
    Color(0xFF18181B), // Negro
    Color(0xFFF8FAFC), // Blanco
    Color(0xFF94A3B8), // Gris Platinado
    Color(0xFF14532D), // Verde Bosque
    Color(0xFF1E3A8A), // Azul Marino
  ];

  final List<String> _sizes = const ['S', 'M', 'L', 'XL', 'Oversize'];

  @override
  void dispose() {
    _promptController.dispose();
    super.dispose();
  }

  /// Construye la URL de generación de imagen por IA a partir del prompt escrito por el usuario.
  void _generateAiDesign() {
    final loc = context.read<LocaleProvider>();
    final prompt = _promptController.text.trim();

    if (prompt.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.t('lab_prompt_required'))),
      );
      return;
    }

    final encoded = Uri.encodeComponent(
      '$prompt, streetwear graphic t-shirt print design, centered vector illustration, clean edges',
    );
    final seed = DateTime.now().millisecondsSinceEpoch;

    setState(() {
      _localImageBytes = null;
      _isGenerating = true;
      _printOffset = Offset.zero;
      _aiImageUrl =
          'https://image.pollinations.ai/prompt/$encoded?width=512&height=512&nologo=true&seed=$seed';
    });
  }

  /// Permite cargar una ilustración o foto propia desde la galería del dispositivo.
  Future<void> _pickLocalImage() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (file == null) return;

    final bytes = await file.readAsBytes();
    setState(() {
      _aiImageUrl = null;
      _localImageBytes = bytes;
      _printOffset = Offset.zero;
      _isGenerating = false;
    });
  }

  /// Captura el lienzo personalizado, sube la vista previa a Cloudinary y agrega la prenda al carrito.
  Future<void> _addCustomToCart() async {
    final loc = context.read<LocaleProvider>();
    final cart = context.read<CartProvider>();
    final user = context.read<AuthProvider>().user;

    if (_aiImageUrl == null && _localImageBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.t('lab_design_required'))),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      String finalImageUrl;

      try {
        final boundary = _canvasKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
        final image = await boundary!.toImage(pixelRatio: 2.0);
        final byteData =
            await image.toByteData(format: ui.ImageByteFormat.png);
        final pngBytes = byteData!.buffer.asUint8List();

        finalImageUrl = await _cloudinaryService.uploadBytes(
          pngBytes,
          category: 'custom_lab',
          fileName: 'custom_${DateTime.now().millisecondsSinceEpoch}.png',
        );
      } catch (_) {
        // Respaldo en Web si CORS impide exportar el canvas con una imagen externa
        if (_localImageBytes != null) {
          finalImageUrl = await _cloudinaryService.uploadBytes(
            _localImageBytes!,
            category: 'custom_lab',
            fileName: 'custom_${DateTime.now().millisecondsSinceEpoch}.png',
          );
        } else {
          finalImageUrl = _aiImageUrl!;
        }
      }

      final customProduct = ProductModel(
        id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
        sellerId: user?.uid ?? 'custom_lab',
        storeName: 'M-Commerce Lab',
        title: _promptController.text.trim().isNotEmpty
            ? '${loc.t('lab_custom_title')}: ${_promptController.text.trim()}'
            : loc.t('lab_custom_title'),
        description: 'Diseño personalizado creado en el Estudio IA.',
        price: 499,
        category: 'ropa',
        imageUrl: finalImageUrl,
        stock: 10,
        sizes: [_selectedSize],
        isCustomizable: true,
        createdAt: DateTime.now(),
      );

      cart.addItem(customProduct, size: _selectedSize);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(loc.t('added_to_cart')),
            backgroundColor: AppColors.primary,
          ),
        );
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
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocaleProvider>();
    final cartCount = context.watch<CartProvider>().itemCount;

    return Scaffold(
      appBar: AppBar(
        title: Text(loc.t('lab_title')),
        actions: [
          IconButton(
            tooltip: loc.t('cart_title'),
            icon: Badge(
              isLabelVisible: cartCount > 0,
              label: Text('$cartCount'),
              backgroundColor: AppColors.dropAccent,
              child: const Icon(Icons.shopping_bag_outlined),
            ),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CartScreen()),
              );
            },
          ),
          const LogoutButton(),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Lienzo interactivo de la prenda (playera + estampado arrastrable)
            RepaintBoundary(
              key: _canvasKey,
              child: Container(
                height: 330,
                decoration: AppTheme.platinumCardDecoration(radius: 26),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size(270, 270),
                      painter: _TShirtPainter(color: _garmentColor),
                    ),
                    if (_localImageBytes != null || _aiImageUrl != null)
                      Transform.translate(
                        offset: _printOffset,
                        child: GestureDetector(
                          onPanUpdate: (details) {
                            setState(() {
                              _printOffset = Offset(
                                (_printOffset.dx + details.delta.dx)
                                    .clamp(-60.0, 60.0),
                                (_printOffset.dy + details.delta.dy)
                                    .clamp(-70.0, 70.0),
                              );
                            });
                          },
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: SizedBox(
                              width: _printScale,
                              height: _printScale,
                              child: _localImageBytes != null
                                  ? Image.memory(
                                      _localImageBytes!,
                                      fit: BoxFit.contain,
                                    )
                                  : Image.network(
                                      _aiImageUrl!,
                                      fit: BoxFit.contain,
                                      loadingBuilder:
                                          (context, child, progress) {
                                        if (progress == null) {
                                          if (_isGenerating) {
                                            WidgetsBinding.instance
                                                .addPostFrameCallback((_) {
                                              if (mounted) {
                                                setState(
                                                  () => _isGenerating = false,
                                                );
                                              }
                                            });
                                          }
                                          return child;
                                        }
                                        return const Center(
                                          child: CircularProgressIndicator(
                                            color: AppColors.aiAccent,
                                            strokeWidth: 2.5,
                                          ),
                                        );
                                      },
                                      errorBuilder: (_, _, _) => const Icon(
                                        Icons.broken_image_outlined,
                                        color: Colors.white70,
                                        size: 36,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      bottom: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          loc.t('lab_drag_hint'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Prompt IA + botones de generación / subida
            TextField(
              controller: _promptController,
              decoration: InputDecoration(
                hintText: loc.t('lab_prompt_hint'),
                prefixIcon: const Icon(
                  Icons.auto_awesome_rounded,
                  color: AppColors.aiAccent,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.aiAccent,
                    ),
                    onPressed: _isGenerating ? null : _generateAiDesign,
                    icon: const Icon(Icons.auto_awesome, size: 18),
                    label: Text(loc.t('lab_generate_ai')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickLocalImage,
                    icon: const Icon(Icons.upload_outlined, size: 18),
                    label: Text(loc.t('lab_upload_own')),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Controles de color, tamaño del estampado y talla
            Container(
              padding: const EdgeInsets.all(16),
              decoration: AppTheme.platinumCardDecoration(
                radius: 20,
                elevated: false,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    loc.t('lab_garment_color'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: _garmentColors.map((color) {
                      final isSelected = _garmentColor == color;
                      return GestureDetector(
                        onTap: () => setState(() => _garmentColor = color),
                        child: Container(
                          margin: const EdgeInsets.only(right: 12),
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.aiAccent
                                  : Colors.white,
                              width: isSelected ? 3 : 2,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    loc.t('lab_print_size'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Slider(
                    value: _printScale,
                    min: 60,
                    max: 160,
                    activeColor: AppColors.aiAccent,
                    onChanged: (val) => setState(() => _printScale = val),
                  ),
                  Text(
                    loc.t('select_size'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: _sizes.map((size) {
                      final isSelected = _selectedSize == size;
                      return ChoiceChip(
                        label: Text(size),
                        selected: isSelected,
                        selectedColor: AppColors.primary,
                        labelStyle: TextStyle(
                          color: isSelected
                              ? Colors.white
                              : AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                        onSelected: (_) => setState(() => _selectedSize = size),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            FilledButton(
              onPressed: _isSaving ? null : _addCustomToCart,
              child: _isSaving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text('${loc.t('lab_add_custom')} · \$499 MXN'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dibuja la silueta vectorial de una playera con sombra suave y color dinámico.
class _TShirtPainter extends CustomPainter {
  final Color color;

  _TShirtPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final path = Path()
      ..moveTo(w * 0.34, h * 0.08)
      ..quadraticBezierTo(w * 0.50, h * 0.16, w * 0.66, h * 0.08)
      ..lineTo(w * 0.84, h * 0.14)
      ..lineTo(w * 0.96, h * 0.36)
      ..lineTo(w * 0.80, h * 0.44)
      ..lineTo(w * 0.74, h * 0.33)
      ..lineTo(w * 0.76, h * 0.92)
      ..lineTo(w * 0.24, h * 0.92)
      ..lineTo(w * 0.26, h * 0.33)
      ..lineTo(w * 0.20, h * 0.44)
      ..lineTo(w * 0.04, h * 0.36)
      ..lineTo(w * 0.16, h * 0.14)
      ..close();

    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.14)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    canvas.drawPath(path.shift(const Offset(0, 6)), shadowPaint);

    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, fillPaint);

    final borderPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawPath(path, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _TShirtPainter oldDelegate) =>
      oldDelegate.color != color;
}
