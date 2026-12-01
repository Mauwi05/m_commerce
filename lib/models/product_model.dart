import 'package:cloud_firestore/cloud_firestore.dart';

/// Modelo de producto almacenado en la colección `products` de Cloud Firestore.
class ProductModel {
  final String id; // ID del documento generado por Firestore
  final String sellerId; // UID del vendedor dueño del artículo
  final String storeName; // Nombre de la tienda que lo vende
  final String title;
  final String description;
  final double price;
  final String category; // 'ropa', 'joyeria', 'accesorios'
  final String imageUrl; // URL pública alojada en Cloudinary
  final int stock; // Unidades disponibles para compra
  final List<String> sizes; // Tallas disponibles (ej. S, M, L, XL, Oversize)
  final bool isDrop; // Si pertenece a un lanzamiento de edición limitada
  final DateTime? dropEndTime; // Fecha/hora límite del Drop
  final bool isCustomizable; // Si permite estampar diseños en el Custom Lab IA
  final DateTime createdAt;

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
