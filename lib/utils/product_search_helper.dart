import '../models/product_model.dart';

/// Contenedor del resultado de búsqueda que separa las coincidencias exactas
/// de los artículos sugeridos por relación de categoría o palabras afines.
class ProductSearchResults {
  // Artículos cuyo nombre, descripción, tienda o categoría coinciden directamente con la búsqueda.
  final List<ProductModel> directMatches;
  // Artículos sugeridos de la misma categoría o familia semántica sin repetir los directos.
  final List<ProductModel> relatedMatches;

  const ProductSearchResults({
    required this.directMatches,
    required this.relatedMatches,
  });
}

/// Motor ligero de búsqueda en memoria y recomendación de artículos relacionados.
/// Normaliza acentos/mayúsculas y detecta afinidad por vocabulario de cada categoría.
class ProductSearchHelper {
  // Diccionario semántico para relacionar términos de búsqueda con categorías del catálogo.
  static const Map<String, List<String>> _categoryKeywords = {
    'ropa': [
      'ropa',
      'apparel',
      'playera',
      'camisa',
      'camiseta',
      'hoodie',
      'sudadera',
      'pantalon',
      'chamarra',
      'streetwear',
      'oversize',
      'prenda',
      'moda',
    ],
    'tecnologia': [
      'tecnologia',
      'tech',
      'celular',
      'telefono',
      'laptop',
      'computadora',
      'audifonos',
      'bocina',
      'smartwatch',
      'tablet',
      'gadget',
      'cargador',
      'monitor',
    ],
    'videojuegos': [
      'videojuegos',
      'gaming',
      'juego',
      'consola',
      'playstation',
      'ps5',
      'xbox',
      'nintendo',
      'switch',
      'control',
      'gamer',
    ],
    'juguetes': [
      'juguetes',
      'toys',
      'juguete',
      'figura',
      'coleccionable',
      'funko',
      'lego',
      'muneco',
      'anime',
      'peluche',
    ],
    'joyeria': [
      'joyeria',
      'jewelry',
      'collar',
      'anillo',
      'cadena',
      'pulsera',
      'aretes',
      'plata',
      'oro',
      'dije',
      'reloj',
    ],
    'accesorios': [
      'accesorios',
      'accessories',
      'gorra',
      'lentes',
      'gafas',
      'mochila',
      'bolsa',
      'cartera',
      'cinturon',
      'llavero',
      'funda',
    ],
  };

  /// Convierte un texto a minúsculas y elimina tildes para comparar sin errores ortográficos.
  static String normalize(String input) {
    return input
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ü', 'u')
        .replaceAll('ñ', 'n')
        .trim();
  }

  /// Filtra el catálogo según la consulta del usuario y devuelve tanto coincidencias exactas
  /// como artículos relacionados de la misma categoría o tienda.
  static ProductSearchResults searchWithRelated({
    required List<ProductModel> allProducts,
    required String query,
    String selectedCategory = 'todo',
  }) {
    // Subconjunto inicial filtrado por la categoría seleccionada en las píldoras superiores.
    final categoryBase = selectedCategory == 'todo'
        ? allProducts
        : allProducts.where((p) => p.category == selectedCategory).toList();

    // Consulta limpia en minúsculas y sin acentos.
    final cleanQuery = normalize(query);
    if (cleanQuery.isEmpty) {
      return ProductSearchResults(
        directMatches: categoryBase,
        relatedMatches: const [],
      );
    }

    // Divide la frase buscada en palabras individuales para soportar búsquedas compuestas.
    final tokens = cleanQuery
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();

    bool matchesAllTokens(ProductModel product) {
      final searchable = normalize(
        '${product.title} ${product.description} ${product.storeName} ${product.category}',
      );
      return tokens.every(searchable.contains);
    }

    bool matchesAnyToken(ProductModel product) {
      final searchable = normalize(
        '${product.title} ${product.description} ${product.storeName}',
      );
      return tokens.where((t) => t.length >= 3).any(searchable.contains);
    }

    List<ProductModel> direct =
        categoryBase.where(matchesAllTokens).toList();

    // Si la frase tenía varias palabras y no hubo match completo, intenta coincidencia parcial.
    if (direct.isEmpty && tokens.length > 1) {
      direct = categoryBase.where(matchesAnyToken).toList();
    }

    // IDs de coincidencias directas para excluirlos de la lista de sugerencias relacionadas.
    final directIds = direct.map((p) => p.id).toSet();
    // Conjunto de categorías afines inferidas a partir de los resultados y palabras buscadas.
    final relatedCategories = <String>{
      ...direct.map((p) => p.category),
    };
    // Tiendas presentes en los resultados directos para sugerir otros artículos de esa marca.
    final relatedStores = <String>{
      ...direct.map((p) => normalize(p.storeName)),
    };

    // Detecta categorías semánticamente relacionadas con las palabras que escribió el usuario.
    _categoryKeywords.forEach((catId, words) {
      final hasAffinity = tokens.any(
        (token) => words.any((w) => w.contains(token) || token.contains(w)),
      );
      if (hasAffinity) {
        relatedCategories.add(catId);
      }
    });

    if (selectedCategory != 'todo') {
      relatedCategories.add(selectedCategory);
    }

    final relatedPool = selectedCategory == 'todo' ? allProducts : categoryBase;
    final related = relatedPool.where((product) {
      if (directIds.contains(product.id)) return false;
      return relatedCategories.contains(product.category) ||
          relatedStores.contains(normalize(product.storeName));
    }).toList();

    return ProductSearchResults(
      directMatches: direct,
      relatedMatches: related,
    );
  }

  /// Obtiene los artículos relacionados a un producto específico para mostrarlos en su pantalla de detalle.
  static List<ProductModel> getRelatedForProduct(
    ProductModel target,
    List<ProductModel> allProducts, {
    int limit = 6,
  }) {
    // Prioridad 1: artículos que pertenecen exactamente a la misma categoría.
    final sameCategory = <ProductModel>[];
    // Prioridad 2: artículos publicados por la misma tienda en otras categorías.
    final sameStoreOtherCat = <ProductModel>[];

    for (final item in allProducts) {
      if (item.id == target.id) continue;
      if (item.category == target.category) {
        sameCategory.add(item);
      } else if (normalize(item.storeName) == normalize(target.storeName)) {
        sameStoreOtherCat.add(item);
      }
    }

    return [...sameCategory, ...sameStoreOtherCat].take(limit).toList();
  }
}
