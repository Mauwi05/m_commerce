import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/product_model.dart';
import '../providers/cart_provider.dart';
import '../providers/locale_provider.dart';
import '../services/product_service.dart';
import '../theme/app_theme.dart';
import '../utils/currency_formatter.dart';
import '../utils/product_search_helper.dart';
import '../widgets/cart_action_icon.dart';
import '../widgets/glass_container.dart';
import '../widgets/messages_action_icon.dart';
import '../widgets/product_card.dart';

/// Pantalla de detalle del artículo con selección de talla, indicador de stock,
/// compra rápida y carrusel de artículos relacionados de la misma categoría o tienda.
class ProductDetailScreen extends StatefulWidget {
  // Producto seleccionado desde el catálogo, Drops o el carrito para inspeccionar a detalle.
  final ProductModel product;

  const ProductDetailScreen({super.key, required this.product});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  // Servicio de productos para cargar sugerencias relacionadas en tiempo real.
  final _productService = ProductService();
  // Talla marcada actualmente por el usuario (`null` cuando el producto no maneja tallas).
  String? _selectedSize;

  @override
  void initState() {
    super.initState();
    if (widget.product.sizes.isNotEmpty) {
      _selectedSize = widget.product.sizes.first;
    }
  }

  /// Verifica talla y disponibilidad antes de insertar el producto en CartProvider.
  void _handleAddToCart() {
    final loc = context.read<LocaleProvider>();
    final cart = context.read<CartProvider>();

    if (widget.product.sizes.isNotEmpty && _selectedSize == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.t('size_required'))),
      );
      return;
    }

    final added = cart.addItem(widget.product, size: _selectedSize);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          added ? loc.t('added_to_cart') : loc.t('stock_limit_reached'),
        ),
        backgroundColor: added ? AppColors.primary : Colors.redAccent,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocaleProvider>();
    final product = widget.product;
    final isOutOfStock = product.stock <= 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(loc.t('product_detail')),
        actions: const [
          MessagesActionIcon(),
          CartActionIcon(),
          SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 360,
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: AppTheme.platinumCardDecoration(radius: 26),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: CachedNetworkImage(
                      imageUrl: product.imageUrl,
                      fit: BoxFit.cover,
                      memCacheWidth: 1000,
                      placeholder: (_, _) => const Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      errorWidget: (_, _, _) => const Icon(
                        Icons.image_not_supported_outlined,
                        size: 40,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  if (product.isDrop)
                    Positioned(
                      top: 12,
                      left: 12,
                      child: GlassContainer(
                        borderRadius: 12,
                        blur: 10,
                        color: AppColors.dropAccent.withValues(alpha: 0.9),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        child: Text(
                          loc.t('badge_drop'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '${loc.t('sold_by')} ${product.storeName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isOutOfStock
                        ? Colors.redAccent.withValues(alpha: 0.12)
                        : AppColors.platinumLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    isOutOfStock
                        ? loc.t('out_of_stock')
                        : '${loc.t('available_stock')}: ${product.stock}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isOutOfStock
                          ? Colors.redAccent
                          : AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              product.title,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontSize: 24,
                  ),
            ),
            const SizedBox(height: 20),
            if (product.sizes.isNotEmpty) ...[
              Text(
                loc.t('select_size'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: product.sizes.map((size) {
                  final isSelected = _selectedSize == size;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedSize = size),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.platinumLight,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.platinumBorder,
                        ),
                      ),
                      child: Text(
                        size,
                        style: TextStyle(
                          color: isSelected
                              ? Colors.white
                              : AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 24),
            ],
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: AppTheme.platinumCardDecoration(
                radius: 20,
                elevated: false,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    loc.t('description'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    product.description,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),

            // Carrusel horizontal de Artículos Relacionados (misma categoría o tienda)
            if (!product.id.startsWith('custom_'))
              StreamBuilder<List<ProductModel>>(
                stream: _productService.getProductsStream(),
                builder: (context, snapshot) {
                  final allProducts = snapshot.data ?? [];
                  final related = ProductSearchHelper.getRelatedForProduct(
                    product,
                    allProducts,
                  );

                  if (related.isEmpty) return const SizedBox.shrink();

                  return Padding(
                    padding: const EdgeInsets.only(top: 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          loc.t('related_items_title'),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 270,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: related.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 14),
                            itemBuilder: (context, index) {
                              final item = related[index];
                              return SizedBox(
                                width: 168,
                                child: ProductCard(
                                  product: item,
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            ProductDetailScreen(product: item),
                                      ),
                                    );
                                  },
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        decoration: BoxDecoration(
          color: AppColors.background,
          border: const Border(
            top: BorderSide(color: AppColors.border),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          child: Row(
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    loc.t('total'),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Text(
                    CurrencyFormatter.formatMxn(product.price),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ],
              ),
              const SizedBox(width: 20),
              Expanded(
                child: FilledButton(
                  onPressed: isOutOfStock ? null : _handleAddToCart,
                  child: Text(
                    isOutOfStock
                        ? loc.t('out_of_stock')
                        : loc.t('add_to_cart'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
