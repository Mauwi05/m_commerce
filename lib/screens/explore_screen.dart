import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/product_model.dart';
import '../providers/locale_provider.dart';
import '../services/product_service.dart';
import '../theme/app_theme.dart';
import '../utils/product_search_helper.dart';
import '../widgets/brand_app_bar_title.dart';
import '../widgets/cart_action_icon.dart';
import '../widgets/glass_container.dart';
import '../widgets/language_toggle_button.dart';
import '../widgets/logout_button.dart';
import '../widgets/messages_action_icon.dart';
import '../widgets/product_card.dart';
import 'product_detail_screen.dart';

/// Pantalla principal del catálogo en tiempo real con Hero Banner, buscador inteligente
/// con artículos relacionados, filtros por categoría y accesos rápidos a mensajes y carrito.
class ExploreScreen extends StatefulWidget {
  // Callback recibido desde `HomeScreen` para saltar directo a la pestaña de Drops (índice 1).
  final VoidCallback onGoToDrops;

  const ExploreScreen({super.key, required this.onGoToDrops});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  // Servicio que provee el stream en vivo de la colección `products` en Firestore.
  final _productService = ProductService();
  // Controlador de la barra de búsqueda de productos y artículos relacionados.
  final _searchController = TextEditingController();
  // Categoría activa en las píldoras de filtro ('todo' muestra todas sin filtrar).
  String _selectedCategory = 'todo';
  // Texto actual escrito en el buscador para filtrar el catálogo en tiempo real.
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Abre la vista detallada del producto seleccionado.
  void _openProductDetail(ProductModel product) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProductDetailScreen(product: product),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocaleProvider>();

    final categories = [
      {'id': 'todo', 'label': loc.t('cat_all')},
      {'id': 'ropa', 'label': loc.t('cat_clothing')},
      {'id': 'tecnologia', 'label': loc.t('cat_tech')},
      {'id': 'videojuegos', 'label': loc.t('cat_gaming')},
      {'id': 'juguetes', 'label': loc.t('cat_toys')},
      {'id': 'joyeria', 'label': loc.t('cat_jewelry')},
      {'id': 'accesorios', 'label': loc.t('cat_accessories')},
    ];

    return Scaffold(
      appBar: AppBar(
        title: const BrandAppBarTitle(
          title: 'M-COMMERCE',
          logoSize: 28,
        ),
        actions: const [
          LanguageToggleButton(compact: true),
          MessagesActionIcon(),
          CartActionIcon(),
          LogoutButton(),
          SizedBox(width: 4),
        ],
      ),
      // Escucha los productos de Firestore en vivo y ejecuta el buscador + filtro en memoria.
      body: StreamBuilder<List<ProductModel>>(
        stream: _productService.getProductsStream(),
        builder: (context, snapshot) {
          final allProducts = snapshot.data ?? [];
          final isSearching = _searchQuery.trim().isNotEmpty;
          final searchResults = ProductSearchHelper.searchWithRelated(
            allProducts: allProducts,
            query: _searchQuery,
            selectedCategory: _selectedCategory,
          );
          final directProducts = searchResults.directMatches;
          final relatedProducts = searchResults.relatedMatches;

          return CustomScrollView(
            slivers: [
              // Barra de búsqueda de productos y artículos relacionados
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _searchQuery = value),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: loc.t('search_products_hint'),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: AppColors.textSecondary,
                      ),
                      suffixIcon: isSearching
                          ? IconButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 20,
                                color: AppColors.textSecondary,
                              ),
                            )
                          : null,
                    ),
                  ),
                ),
              ),

              // Oculta el Hero Banner mientras el usuario escribe en el buscador para dar prioridad visual a los resultados
              if (!isSearching)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    child: _buildHeroBanner(loc),
                  ),
                ),

              // Píldoras horizontales de categorías
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 44,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    scrollDirection: Axis.horizontal,
                    itemCount: categories.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      final cat = categories[index];
                      final isSelected = _selectedCategory == cat['id'];

                      return GestureDetector(
                        onTap: () =>
                            setState(() => _selectedCategory = cat['id']!),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.surface,
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Text(
                            cat['label']!,
                            style: TextStyle(
                              color: isSelected
                                  ? Colors.white
                                  : AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 20)),

              if (snapshot.connectionState == ConnectionState.waiting)
                const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (directProducts.isEmpty && relatedProducts.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            isSearching
                                ? Icons.search_off_rounded
                                : Icons.inventory_2_outlined,
                            size: 48,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            isSearching
                                ? loc.t('search_no_exact')
                                : loc.t('empty_title'),
                            style: Theme.of(context).textTheme.titleMedium,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isSearching
                                ? loc.t('search_no_results_sub')
                                : loc.t('empty_subtitle'),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else ...[
                // Aviso compacto cuando no hubo coincidencia exacta pero sí hay artículos relacionados
                if (isSearching && directProducts.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: AppTheme.platinumCardDecoration(
                          radius: 14,
                          elevated: false,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.auto_awesome_outlined,
                              size: 18,
                              color: AppColors.aiAccent,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                loc.t('search_no_exact'),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                // Cuadrícula principal de coincidencias directas
                if (directProducts.isNotEmpty)
                  _buildProductSliverGrid(
                    directProducts,
                    bottomPadding: relatedProducts.isNotEmpty ? 28 : 120,
                  ),

                // Sección de Artículos Relacionados con la búsqueda
                if (isSearching && relatedProducts.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.recommend_outlined,
                            size: 20,
                            color: AppColors.aiAccent,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              loc.t('related_to_search'),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  _buildProductSliverGrid(relatedProducts),
                ],
              ],
            ],
          );
        },
      ),
    );
  }

  /// Construye una cuadrícula Sliver reutilizable de 2 columnas para catálogo o relacionados.
  Widget _buildProductSliverGrid(
    List<ProductModel> products, {
    double bottomPadding = 120,
  }) {
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, bottomPadding),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 24,
          crossAxisSpacing: 16,
          childAspectRatio: 0.62,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final item = products[index];
            return ProductCard(
              product: item,
              onTap: () => _openProductDetail(item),
            );
          },
          childCount: products.length,
        ),
      ),
    );
  }

  /// Banner editorial superior con tipografía de marca de agua y acceso rápido a Drops.
  Widget _buildHeroBanner(LocaleProvider loc) {
    return Container(
      height: 190,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [Color(0xFF141418), Color(0xFF2B2B36)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -6,
            bottom: -18,
            child: Text(
              loc.t('hero_watermark'),
              style: AppTheme.editorialTitle(
                fontSize: 96,
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                GlassContainer(
                  borderRadius: 20,
                  blur: 8,
                  color: AppColors.dropAccent.withValues(alpha: 0.9),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  child: Text(
                    loc.t('hero_badge'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      loc.t('hero_title'),
                      style: AppTheme.editorialTitle(
                        fontSize: 30,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: widget.onGoToDrops,
                      child: GlassContainer(
                        borderRadius: 30,
                        blur: 10,
                        color: Colors.white.withValues(alpha: 0.16),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              loc.t('hero_cta'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.arrow_forward,
                              color: Colors.white,
                              size: 14,
                            ),
                          ],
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
    );
  }
}
