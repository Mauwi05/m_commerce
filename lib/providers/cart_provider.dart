import 'package:flutter/material.dart';
import '../models/cart_item_model.dart';
import '../models/product_model.dart';

/// Provider que administra los productos en el carrito de compras y valida límites de stock.
class CartProvider extends ChangeNotifier {
  // Mapa indexado por `<productId>_<talla>` para separar tallas de una misma prenda.
  final Map<String, CartItemModel> _items = {};

  List<CartItemModel> get items => _items.values.toList();

  bool get isEmpty => _items.isEmpty;

  /// Suma total de piezas acumuladas en el carrito (para el Badge del ícono).
  int get itemCount =>
      _items.values.fold(0, (sum, item) => sum + item.quantity);

  /// Monto total a pagar sumando los subtotales de todos los renglones.
  double get totalAmount =>
      _items.values.fold(0.0, (sum, item) => sum + item.subtotal);

  /// Agrega un artículo al carrito verificando que no supere el stock disponible.
  /// Devuelve `false` si ya no hay unidades suficientes.
  bool addItem(ProductModel product, {String? size, int quantity = 1}) {
    if (product.stock <= 0) return false;

    final key = '${product.id}_${size ?? 'default'}';

    if (_items.containsKey(key)) {
      final current = _items[key]!;
      if (current.quantity + quantity > product.stock) {
        return false;
      }
      current.quantity += quantity;
    } else {
      if (quantity > product.stock) return false;
      _items[key] = CartItemModel(
        product: product,
        selectedSize: size,
        quantity: quantity,
      );
    }

    notifyListeners();
    return true;
  }

  /// Aumenta en 1 la cantidad de un renglón si el stock del producto lo permite.
  bool incrementQuantity(String key) {
    final item = _items[key];
    if (item == null) return false;
    if (item.quantity >= item.product.stock) return false;

    item.quantity += 1;
    notifyListeners();
    return true;
  }

  /// Disminuye en 1 la cantidad; si llega a 0, elimina el renglón del carrito.
  void decrementQuantity(String key) {
    final item = _items[key];
    if (item == null) return;

    if (item.quantity > 1) {
      item.quantity -= 1;
    } else {
      _items.remove(key);
    }
    notifyListeners();
  }

  /// Quita por completo un renglón del carrito.
  void removeItem(String key) {
    _items.remove(key);
    notifyListeners();
  }

  /// Vacía el carrito (se llama automáticamente al confirmar un pedido).
  void clearCart() {
    _items.clear();
    notifyListeners();
  }
}
