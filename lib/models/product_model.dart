import 'package:cloud_firestore/cloud_firestore.dart';

/// Modelo de producto almacenado en la colección `products` de Cloud Firestore.
class ProductModel {
  final String id; // ID del documento generado por Firestore
  final String sellerId; // UID del vendedor dueño del artículo
  final String storeName; // Nombre comercial de la tienda que lo vende
  final String title; // Nombre público del producto en el catálogo
  final String description; // Detalle de materiales, estado o características
  final double price; // Precio unitario en pesos mexicanos ($MXN)
  final String category; // Categoría para filtrado ('ropa', 'tecnologia', 'videojuegos', 'juguetes', 'joyeria', 'accesorios')
  final String imageUrl; // URL pública de la fotografía alojada en Cloudinary
  final int stock; // Unidades disponibles actualmente para compra
  final List<String> sizes; // Tallas disponibles ordenadas de S a Oversize (vacío si no es ropa)
  final bool isDrop; // `true` si pertenece a un lanzamiento exclusivo con cuenta regresiva
  final DateTime? dropEndTime; // Fecha y hora exacta en que finaliza el Drop (72h)
  final bool isCustomizable; // `true` si admite personalización en el Estudio de Diseño 3D
  final DateTime createdAt; // Fecha de publicación para ordenar del más reciente al más antiguo

  ProductModel({
    required this.id,
    required this.sellerId,
    required this.storeName,
    required this.title,
    required this.description,
    required this.price,
    required this.category,
    required this.imageUrl,
    required this.stock,
    this.sizes = const [],
    this.isDrop = false,
    this.dropEndTime,
    this.isCustomizable = false,
    required this.createdAt,
  });

  /// Convierte el producto en un mapa listo para guardarse en Firestore.
  Map<String, dynamic> toMap() {
    return {
      'sellerId': sellerId,
      'storeName': storeName,
      'title': title,
      'description': description,
      'price': price,
      'category': category,
      'imageUrl': imageUrl,
      'stock': stock,
      'sizes': sizes,
      'isDrop': isDrop,
      'dropEndTime':
          dropEndTime != null ? Timestamp.fromDate(dropEndTime!) : null,
      'isCustomizable': isCustomizable,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  /// Orden estándar de tallas de menor a mayor + Oversize al final.
  static const List<String> _sizeOrder = [
    'XS',
    'S',
    'M',
    'L',
    'XL',
    'XXL',
    'Oversize',
  ];

  /// Ordena cualquier lista de tallas respetando la secuencia S -> M -> L -> XL -> Oversize.
  static List<String> sortSizes(List<String> rawSizes) {
    final sorted = List<String>.from(rawSizes);
    sorted.sort((a, b) {
      final indexA = _sizeOrder.indexOf(a);
      final indexB = _sizeOrder.indexOf(b);
      final rankA = indexA == -1 ? 999 : indexA;
      final rankB = indexB == -1 ? 999 : indexB;
      return rankA != rankB ? rankA.compareTo(rankB) : a.compareTo(b);
    });
    return sorted;
  }

  /// Crea una instancia de `ProductModel` desde los datos de un documento de Firestore.
  factory ProductModel.fromMap(String id, Map<String, dynamic> map) {
    return ProductModel(
      id: id,
      sellerId: map['sellerId'] ?? '',
      storeName: map['storeName'] ?? 'Tienda',
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      price: (map['price'] ?? 0).toDouble(),
      category: map['category'] ?? 'ropa',
      imageUrl: map['imageUrl'] ?? '',
      stock: map['stock'] ?? 0,
      sizes: sortSizes(List<String>.from(map['sizes'] ?? [])),
      isDrop: map['isDrop'] ?? false,
      dropEndTime: (map['dropEndTime'] as Timestamp?)?.toDate(),
      isCustomizable: map['isCustomizable'] ?? false,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
