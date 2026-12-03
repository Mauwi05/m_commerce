import 'product_model.dart';

/// Modelo que representa un renglón dentro del carrito de compras en memoria.
class CartItemModel {
  // Producto completo asociado a este renglón del carrito.
  final ProductModel product;
  // Talla elegida por el comprador (ej. 'M', 'Oversize'), o `null` si el artículo no usa tallas.
  final String? selectedSize;
  // Cantidad de unidades solicitadas de este producto en esta talla específica.
  int quantity;

  CartItemModel({
    required this.product,
    this.selectedSize,
    this.quantity = 1,
  });

  /// Llave compuesta única (`<idProducto>_<talla>`).
  /// Sirve para que una misma playera en talla 'S' y en talla 'XL' sean dos renglones separados.
  String get key => '${product.id}_${selectedSize ?? 'default'}';

  /// Calcula dinámicamente cuánto cuesta este renglón (precio unitario × unidades).
  double get subtotal => product.price * quantity;

  /// Empaqueta una copia fija de los datos del producto para guardarla dentro del pedido en Firestore.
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
