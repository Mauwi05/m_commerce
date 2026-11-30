import 'product_model.dart';

/// Representa un renglón dentro del carrito de compras (producto + talla + cantidad).
class CartItemModel {
  final ProductModel product;
  final String? selectedSize;
  int quantity;

  CartItemModel({
    required this.product,
    this.selectedSize,
    this.quantity = 1,
  });

  /// Llave única que distingue el mismo producto cuando se elige en distintas tallas.
  String get key => '${product.id}_${selectedSize ?? 'default'}';

  /// Importe parcial del renglón (precio unitario × cantidad).
  double get subtotal => product.price * quantity;

  /// Serializa el artículo para guardarlo dentro del historial de una orden en Firestore.
  Map<String, dynamic> toOrderItemMap() {
    return {
      'productId': product.id,
      'sellerId': product.sellerId,
      'storeName': product.storeName,
      'title': product.title,
      'imageUrl': product.imageUrl,
      'unitPrice': product.price,
      'selectedSize': selectedSize,
      'quantity': quantity,
      'subtotal': subtotal,
    };
  }
}
