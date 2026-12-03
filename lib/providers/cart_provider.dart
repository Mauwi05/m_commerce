import 'package:flutter/material.dart';
import '../models/cart_item_model.dart';
import '../models/product_model.dart';

/// Gestor de estado (`ChangeNotifier`) del carrito de compras.
/// Controla artículos en memoria, suma totales y evita comprar más unidades de las que existen en stock.
class CartProvider extends ChangeNotifier {
  // Diccionario interno donde la llave es `<idProducto>_<talla>` y el valor es el `CartItemModel`.
  final Map<String, CartItemModel> _items = {};

  /// Devuelve los renglones del carrito en forma de lista para recorrerlos en `ListView`.
  List<CartItemModel> get items => _items.values.toList();

  /// Indica rápidamente si no hay ningún artículo en el carrito.
  bool get isEmpty => _items.isEmpty;

  /// Suma todas las piezas individuales (`quantity`) para mostrar el número en el `Badge` del carrito.
  int get itemCount =>
      _items.values.fold(0, (sum, item) => sum + item.quantity);

  /// Suma el `subtotal` de todos los renglones para obtener el total final en `$MXN`.
  double get totalAmount =>
      _items.values.fold(0.0, (sum, item) => sum + item.subtotal);

  /// Intenta agregar un producto con su talla al carrito.
  /// Devuelve `true` si pudo agregarse o `false` si excedería el stock disponible del producto.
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

  /// Suma 1 unidad a un renglón existente siempre que no rebase `product.stock`.
  bool incrementQuantity(String key) {
    final item = _items[key];
    if (item == null) return false;
    if (item.quantity >= item.product.stock) return false;

    item.quantity += 1;
    notifyListeners();
    return true;
  }

  /// Resta 1 unidad al renglón; si estaba en 1, lo elimina automáticamente del carrito.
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

  /// Elimina directamente un renglón completo del carrito sin importar su cantidad.
  void removeItem(String key) {
    _items.remove(key);
    notifyListeners();
  }

  /// Limpia todo el carrito tras completar exitosamente un Checkout.
  void clearCart() {
    _items.clear();
    notifyListeners();
  }
}
