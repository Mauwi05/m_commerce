import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../config/admin_config.dart';
import '../models/product_model.dart';
import '../providers/cart_provider.dart';
import '../providers/locale_provider.dart';
import '../services/cloudinary_service.dart';
import '../services/image_cutout_service.dart';
import '../services/serper_service.dart';
import '../theme/app_theme.dart';
import '../widgets/brand_app_bar_title.dart';
import '../widgets/cart_action_icon.dart';
import '../widgets/glass_container.dart';
import '../widgets/logout_button.dart';
import '../widgets/messages_action_icon.dart';

/// Estudio de Diseño 3D: permite buscar estampados con Serper.dev o subir imágenes propias,
/// quitarles el fondo automáticamente, aplicar acabado tipo vector/serigrafía y probarlos
/// sobre un mockup 3D realista (Frente y Espalda) antes de enviarlos al carrito.
class CustomLabScreen extends StatefulWidget {
  const CustomLabScreen({super.key});

  @override
  State<CustomLabScreen> createState() => _CustomLabScreenState();
}

class _CustomLabScreenState extends State<CustomLabScreen> {
  // Controlador del texto que escribe el usuario para buscar ideas de estampados.
  final _promptController = TextEditingController();
  // Selector de archivos/galería para subir diseños propios desde el teléfono o PC.
  final _picker = ImagePicker();
  // Servicios externos: subida de captura 3D (Cloudinary), búsqueda visual (Serper) y recorte de fondo.
  final _cloudinaryService = CloudinaryService();
  final _serperService = SerperService();
  final _cutoutService = ImageCutoutService();
  // Llave vinculada al `RepaintBoundary` para convertir el mockup 3D con el diseño en una imagen PNG.
  final GlobalKey _canvasKey = GlobalKey();

  // Constantes de referencia para identificar cuándo usar el render 3D oscuro o blanco nativo.
  static const Color _darkShirtColor = Color(0xFF18181B);
  static const Color _whiteShirtColor = Color(0xFFFFFFFF);

  // Color actual de la prenda seleccionado por el usuario.
  Color _garmentColor = _darkShirtColor;
  // Vista actual del mockup 3D: `false` = Frente, `true` = Espalda.
  bool _isBackView = false;
  // Talla seleccionada que se enviará al carrito junto con la prenda personalizada.
  String _selectedSize = 'Oversize';
  // Tamaño actual en píxeles lógicos del diseño estampado sobre la playera.
  double _printScale = 115;
  // Guarda el tamaño que tenía el diseño justo al empezar un gesto de pellizco con 2 dedos.
  double _baseScaleOnGesture = 115;
  // Desplazamiento (X, Y) del diseño respecto al centro del pecho o espalda.
  Offset _printOffset = const Offset(0, -10);
  // Controla si se dibuja en pantalla el recuadro guía con los 4 círculos de esquina.
  bool _showEditFrame = true;

  // Interruptor para activar/desactivar la eliminación automática del fondo exterior.
  bool _removeBackground = true;
  // Interruptor para activar/desactivar el realce de contraste/tonos tipo serigrafía vectorial.
  bool _vectorEffect = true;
  // Tolerancia de distancia de color (20..85) usada por el algoritmo Flood-Fill al recortar el fondo.
  double _cutoutTolerance = 46.0;

  // Lista de miniaturas devueltas por la última búsqueda en Serper.dev.
  List<SerperImageResult> _searchResults = [];
  // Resultado de búsqueda elegido actualmente (sirve de respaldo si falla la descarga de bytes).
  SerperImageResult? _selectedResult;
  // Número de página actual en Serper para cargar lotes nuevos al tocar "Otras opciones".
  int _searchPage = 1;
  // Bytes originales sin modificar de la imagen actual (para poder reprocesarla al mover sliders/switches).
  Uint8List? _rawDesignBytes;
  // Bytes PNG ya procesados (sin fondo y/o vectorizados) que se pintan sobre la playera 3D.
  Uint8List? _processedPrintBytes;
  // Banderas de carga para mostrar indicadores visuales sin congelar la interfaz.
  bool _isSearching = false;
  bool _isProcessingDesign = false;
  bool _isSaving = false;

  // Paleta de tonos para el mockup 3D manteniendo sombras y pliegues reales
  final List<Color> _garmentColors = const [
    _darkShirtColor, // Negro Carbón
    _whiteShirtColor, // Blanco Estudio
    Color(0xFFB8C0CC), // Gris Platinado
    Color(0xFF2D6A4F), // Verde Bosque
    Color(0xFF2B4C7E), // Azul Marino
    Color(0xFF881337), // Vino Street
    Color(0xFFD6C7B2), // Arena
  ];

  final List<String> _sizes = const ['S', 'M', 'L', 'XL', 'Oversize'];

  @override
  void dispose() {
    _promptController.dispose();
    super.dispose();
  }

  /// Limpia el estampado actual y devuelve la prenda 3D a su estado original en blanco/liso.
  void _resetDesign() {
    setState(() {
      _selectedResult = null;
      _rawDesignBytes = null;
      _processedPrintBytes = null;
      _isProcessingDesign = false;
      _printScale = 115;
      _printOffset = const Offset(0, -10);
    });
  }

  /// Selecciona un diseño de Serper, descarga sus píxeles y le aplica recorte de fondo / vectorizado.
  Future<void> _selectSerperResult(SerperImageResult result) async {
    setState(() {
      _selectedResult = result;
      _printOffset = const Offset(0, -10);
      _showEditFrame = true;
      _isProcessingDesign = true;
    });

    try {
      final rawBytes = await _cutoutService.fetchImageBytes(
        primaryUrl: result.imageUrl,
        fallbackUrl: result.thumbnailUrl,
      );
      if (!mounted) return;
      _rawDesignBytes = rawBytes;
      await _reprocessCurrentDesign();
    } catch (_) {
      // Si falla la descarga directa de bytes, usa el renderizado de red de respaldo
      if (mounted) {
        setState(() {
          _rawDesignBytes = null;
          _processedPrintBytes = null;
          _isProcessingDesign = false;
        });
      }
    }
  }

  /// Reprocesa los bytes en memoria cuando cambian los switches de Quitar Fondo, Vector o Sensibilidad.
  Future<void> _reprocessCurrentDesign() async {
    final raw = _rawDesignBytes;
    if (raw == null) return;

    setState(() => _isProcessingDesign = true);
    try {
      final processed = await _cutoutService.processDesignBytes(
        raw,
        removeBackground: _removeBackground,
        vectorEffect: _vectorEffect,
        tolerance: _cutoutTolerance,
      );
      if (!mounted) return;
      setState(() {
        _processedPrintBytes = processed;
        _isProcessingDesign = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _processedPrintBytes = raw;
          _isProcessingDesign = false;
        });
      }
    }
  }

  /// Busca ideas visuales en Serper.dev. Si `nextPage` es `true`, trae un lote nuevo de opciones.
  Future<void> _searchDesigns({bool nextPage = false}) async {
    final loc = context.read<LocaleProvider>();
    final query = _promptController.text.trim();

    if (query.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.t('lab_prompt_required'))),
      );
      return;
    }

    FocusScope.of(context).unfocus();
    final targetPage = nextPage ? _searchPage + 1 : 1;
    setState(() => _isSearching = true);

    try {
      final results = await _serperService.searchDesigns(
        query,
        page: targetPage,
      );
      if (!mounted) return;

      setState(() {
        _searchPage = targetPage;
        _searchResults = results;
      });

      if (results.isNotEmpty) {
        await _selectSerperResult(results.first);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(loc.t('lab_no_results'))),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al buscar diseños: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSearching = false);
    }
  }

  /// Carga una imagen desde la galería del usuario y le aplica recorte de fondo / vectorizado al instante.
  Future<void> _pickLocalImage() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
    );
    if (file == null) return;

    final bytes = await file.readAsBytes();
    setState(() {
      _selectedResult = null;
      _rawDesignBytes = bytes;
      _printOffset = const Offset(0, -10);
      _showEditFrame = true;
    });
    await _reprocessCurrentDesign();
  }

  /// Captura el mockup 3D completo con el estampado en alta resolución, lo sube a Cloudinary y lo envía al carrito.
  Future<void> _addCustomToCart() async {
    final loc = context.read<LocaleProvider>();
    final cart = context.read<CartProvider>();

    if (_processedPrintBytes == null && _selectedResult == null) {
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
        final image = await boundary!.toImage(pixelRatio: 2.2);
        final byteData =
            await image.toByteData(format: ui.ImageByteFormat.png);
        final pngBytes = byteData!.buffer.asUint8List();

        finalImageUrl = await _cloudinaryService.uploadBytes(
          pngBytes,
          category: 'custom_lab',
          fileName: 'custom_${DateTime.now().millisecondsSinceEpoch}.png',
        );
      } catch (_) {
        if (_processedPrintBytes != null) {
          finalImageUrl = await _cloudinaryService.uploadBytes(
            _processedPrintBytes!,
            category: 'custom_lab',
            fileName: 'custom_${DateTime.now().millisecondsSinceEpoch}.png',
          );
        } else {
          finalImageUrl = _selectedResult!.thumbnailUrl;
        }
      }

      final sideLabel = _isBackView ? loc.t('lab_back') : loc.t('lab_front');
      // Asigna `AdminConfig.customLabSellerId` para que las compras y mensajes del Custom Lab lleguen solo al Admin.
      final customProduct = ProductModel(
        id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
        sellerId: AdminConfig.customLabSellerId,
        storeName: AdminConfig.customLabStoreName,
        title: _promptController.text.trim().isNotEmpty
            ? '${loc.t('lab_custom_title')} ($sideLabel): ${_promptController.text.trim()}'
            : '${loc.t('lab_custom_title')} ($sideLabel)',
        description: 'Prenda 3D personalizada creada en el Estudio de Diseño.',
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

  /// Renderiza el mockup 3D fotorealista conservando pliegues, costuras y volumen en cualquier color.
  Widget _buildRealistic3DShirt() {
    final isDark = _garmentColor == _darkShirtColor;
    final assetPath = isDark
        ? (_isBackView
            ? 'assets/mockups/tshirt_dark_back.png'
            : 'assets/mockups/tshirt_dark_front.png')
        : (_isBackView
            ? 'assets/mockups/tshirt_white_back.png'
            : 'assets/mockups/tshirt_white_front.png');

    Widget shirtImage = Image.asset(
      assetPath,
      width: 320,
      height: 320,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
    );

    // Si elige un color distinto a negro o blanco puro, multiplica el tono sobre el mockup 3D blanco
    // conservando el 100% de las sombras y arrugas reales de la tela.
    if (!isDark && _garmentColor != _whiteShirtColor) {
      shirtImage = ColorFiltered(
        colorFilter: ColorFilter.mode(_garmentColor, BlendMode.modulate),
        child: shirtImage,
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        shirtImage,
        // Sombra elíptica suave de piso debajo de la prenda (sin bordes cuadrados)
        Container(
          width: 170,
          height: 12,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(100),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.16),
                blurRadius: 16,
                spreadRadius: 1,
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocaleProvider>();
    final hasDesign = _processedPrintBytes != null || _selectedResult != null;

    return Scaffold(
      appBar: AppBar(
        title: BrandAppBarTitle(
          title: loc.t('lab_title'),
        ),
        actions: const [
          MessagesActionIcon(),
          CartActionIcon(),
          LogoutButton(),
          SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Escenario 3D de la prenda con iluminación radial de estudio
            Stack(
              children: [
                // Lienzo limpio de exportación (sin guías ni recuadro de selección)
                RepaintBoundary(
                  key: _canvasKey,
                  child: Container(
                    height: 370,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      gradient: const RadialGradient(
                        center: Alignment(0, -0.15),
                        radius: 0.95,
                        colors: [
                          Color(0xFFFFFFFF),
                          Color(0xFFE5E9F0),
                        ],
                      ),
                      border: Border.all(
                        color: AppColors.platinumBorder,
                        width: 1.2,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: AppColors.cardShadow,
                          blurRadius: 18,
                          offset: Offset(0, 8),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // 1. Mockup 3D realista (Frente o Espalda)
                        _buildRealistic3DShirt(),

                        // 2. Diseño estampado limpio sobre la prenda
                        if (hasDesign)
                          Transform.translate(
                            offset: _printOffset,
                            child: SizedBox(
                              width: _printScale,
                              height: _printScale,
                              child: _processedPrintBytes != null
                                  ? Image.memory(
                                      _processedPrintBytes!,
                                      fit: BoxFit.contain,
                                      filterQuality: FilterQuality.high,
                                    )
                                  : Image.network(
                                      _selectedResult!.imageUrl,
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, _, _) => Image.network(
                                        _selectedResult!.thumbnailUrl,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                // Capa táctil de manipulación directa (mover con 1 dedo, pellizcar con 2 o estirar desde las 4 esquinas)
                if (hasDesign)
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTap: () =>
                          setState(() => _showEditFrame = !_showEditFrame),
                      child: Center(
                        child: Transform.translate(
                          offset: _printOffset,
                          child: SizedBox(
                            width: _printScale + 28,
                            height: _printScale + 28,
                            child: Stack(
                              alignment: Alignment.center,
                              clipBehavior: Clip.none,
                              children: [
                                // Área central para arrastrar y hacer pinch-to-zoom
                                GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => setState(
                                    () => _showEditFrame = !_showEditFrame,
                                  ),
                                  onScaleStart: (_) {
                                    setState(() {
                                      _showEditFrame = true;
                                      _baseScaleOnGesture = _printScale;
                                    });
                                  },
                                  onScaleUpdate: (details) {
                                    setState(() {
                                      _printOffset = Offset(
                                        (_printOffset.dx +
                                                details.focalPointDelta.dx)
                                            .clamp(-60.0, 60.0),
                                        (_printOffset.dy +
                                                details.focalPointDelta.dy)
                                            .clamp(-76.0, 76.0),
                                      );
                                      if (details.pointerCount >= 2) {
                                        _printScale = (_baseScaleOnGesture *
                                                details.scale)
                                            .clamp(48.0, 185.0);
                                      }
                                    });
                                  },
                                  child: Container(
                                    width: _printScale,
                                    height: _printScale,
                                    decoration: _showEditFrame
                                        ? BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(6),
                                            border: Border.all(
                                              color: AppColors.aiAccent
                                                  .withValues(alpha: 0.85),
                                              width: 1.5,
                                            ),
                                          )
                                        : null,
                                  ),
                                ),

                                // 4 nodos circulares en las esquinas para escalar con 1 solo dedo
                                if (_showEditFrame) ...[
                                  Positioned(
                                    top: 0,
                                    left: 0,
                                    child: _buildCornerHandle(
                                      signX: -1,
                                      signY: -1,
                                    ),
                                  ),
                                  Positioned(
                                    top: 0,
                                    right: 0,
                                    child: _buildCornerHandle(
                                      signX: 1,
                                      signY: -1,
                                    ),
                                  ),
                                  Positioned(
                                    bottom: 0,
                                    left: 0,
                                    child: _buildCornerHandle(
                                      signX: -1,
                                      signY: 1,
                                    ),
                                  ),
                                  Positioned(
                                    bottom: 0,
                                    right: 0,
                                    child: _buildCornerHandle(
                                      signX: 1,
                                      signY: 1,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                // Selector flotante Frente / Espalda (fuera del RepaintBoundary para no salir en la foto de compra)
                Positioned(
                  top: 14,
                  right: 14,
                  child: GlassContainer(
                    borderRadius: 22,
                    blur: 12,
                    color: AppColors.primary.withValues(alpha: 0.78),
                    padding: const EdgeInsets.all(4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildSideChip(
                          label: loc.t('lab_front'),
                          selected: !_isBackView,
                          onTap: () => setState(() => _isBackView = false),
                        ),
                        _buildSideChip(
                          label: loc.t('lab_back'),
                          selected: _isBackView,
                          onTap: () => setState(() => _isBackView = true),
                        ),
                      ],
                    ),
                  ),
                ),

                // Indicador de procesamiento o botón para quitar estampado y reiniciar la prenda
                if (_isProcessingDesign)
                  Positioned(
                    top: 14,
                    left: 14,
                    child: GlassContainer(
                      borderRadius: 20,
                      blur: 10,
                      color: AppColors.aiAccent.withValues(alpha: 0.9),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            loc.t('lab_processing_design'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (hasDesign)
                  Positioned(
                    top: 14,
                    left: 14,
                    child: GestureDetector(
                      onTap: _resetDesign,
                      child: GlassContainer(
                        borderRadius: 20,
                        blur: 12,
                        color: AppColors.primary.withValues(alpha: 0.78),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.restart_alt_rounded,
                              color: Colors.white,
                              size: 15,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              loc.t('lab_reset_design'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                // Guía inferior de arrastre (solo visible cuando hay un diseño puesto)
                if (hasDesign)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 12,
                    child: Center(
                      child: IgnorePointer(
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
                            loc.t('lab_pinch_hint'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),

            // Buscador visual Serper.dev + subida desde galería
            TextField(
              controller: _promptController,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _searchDesigns(),
              decoration: InputDecoration(
                hintText: loc.t('lab_search_hint'),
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
                    onPressed: _isSearching ? null : () => _searchDesigns(),
                    icon: _isSearching
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.search_rounded, size: 18),
                    label: Text(loc.t('lab_search_btn')),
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

            // Cuadrícula de resultados visuales con botón para pedir otro lote de diseños
            if (_searchResults.isNotEmpty) ...[
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      loc.t('lab_results_title'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _isSearching
                        ? null
                        : () => _searchDesigns(nextPage: true),
                    style: TextButton.styleFrom(
                      backgroundColor: AppColors.platinumLight,
                      foregroundColor: AppColors.aiAccent,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                        side: const BorderSide(color: AppColors.platinumBorder),
                      ),
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: Text(
                      loc.t('lab_more_options'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _searchResults.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1,
                ),
                itemBuilder: (context, index) {
                  final result = _searchResults[index];
                  final isSelected =
                      _selectedResult?.thumbnailUrl == result.thumbnailUrl;

                  return GestureDetector(
                    onTap: () => _selectSerperResult(result),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.aiAccent
                              : AppColors.platinumBorder,
                          width: isSelected ? 2.5 : 1,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(
                          result.thumbnailUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.image_not_supported_outlined,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],

            const SizedBox(height: 20),

            // Panel de tratamiento de imagen (Quitar fondo + Acabado Vector) y personalización de prenda
            Container(
              padding: const EdgeInsets.all(16),
              decoration: AppTheme.platinumCardDecoration(
                radius: 20,
                elevated: false,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(
                      loc.t('lab_remove_bg'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    subtitle: Text(
                      loc.t('lab_remove_bg_sub'),
                      style: const TextStyle(fontSize: 12),
                    ),
                    activeThumbColor: AppColors.aiAccent,
                    value: _removeBackground,
                    onChanged: (val) {
                      setState(() => _removeBackground = val);
                      _reprocessCurrentDesign();
                    },
                  ),
                  if (_removeBackground && _rawDesignBytes != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      loc.t('lab_cutout_tolerance'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    Slider(
                      value: _cutoutTolerance,
                      min: 20,
                      max: 85,
                      activeColor: AppColors.aiAccent,
                      onChanged: (val) =>
                          setState(() => _cutoutTolerance = val),
                      onChangeEnd: (_) => _reprocessCurrentDesign(),
                    ),
                  ],
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(
                      loc.t('lab_vector_mode'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    subtitle: Text(
                      loc.t('lab_vector_mode_sub'),
                      style: const TextStyle(fontSize: 12),
                    ),
                    activeThumbColor: AppColors.aiAccent,
                    value: _vectorEffect,
                    onChanged: (val) {
                      setState(() => _vectorEffect = val);
                      _reprocessCurrentDesign();
                    },
                  ),
                  const Divider(height: 22),

                  // Selector de color 3D de la prenda
                  Text(
                    loc.t('lab_garment_color'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: _garmentColors.map((color) {
                      final isSelected = _garmentColor == color;
                      return GestureDetector(
                        onTap: () => setState(() => _garmentColor = color),
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.aiAccent
                                  : AppColors.platinumBorder,
                              width: isSelected ? 3 : 1.5,
                            ),
                            boxShadow: [
                              if (isSelected)
                                BoxShadow(
                                  color: AppColors.aiAccent
                                      .withValues(alpha: 0.35),
                                  blurRadius: 8,
                                ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),

                  // Tamaño del estampado
                  Text(
                    loc.t('lab_print_size'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Slider(
                    value: _printScale.clamp(48.0, 185.0),
                    min: 48,
                    max: 185,
                    activeColor: AppColors.aiAccent,
                    onChanged: (val) => setState(() => _printScale = val),
                  ),

                  // Selector de talla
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

  /// Nodo circular de esquina para estirar o encoger el diseño con un solo dedo.
  Widget _buildCornerHandle({required double signX, required double signY}) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanUpdate: (details) {
        final delta =
            (details.delta.dx * signX + details.delta.dy * signY) * 0.9;
        setState(() {
          _printScale = (_printScale + delta).clamp(48.0, 185.0);
        });
      },
      child: Container(
        width: 28,
        height: 28,
        alignment: Alignment.center,
        child: Container(
          width: 13,
          height: 13,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(
              color: AppColors.aiAccent,
              width: 2.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.22),
                blurRadius: 4,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Botón compacto para alternar entre vista Frontal y Trasera del mockup 3D.
  Widget _buildSideChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppColors.primary : Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
