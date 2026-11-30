import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/cart_item_model.dart';
import '../models/order_model.dart';

/// Servicio encargado de registrar compras y descontar stock en Firestore.
class OrderService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Crea el documento en `orders` y descuenta el inventario de cada artículo en un solo lote atómico (`WriteBatch`).
  Future<String> createOrder({
    required OrderModel order,
    required List<CartItemModel> cartItems,
  }) async {
    final batch = _firestore.batch();
    final orderRef = _firestore.collection('orders').doc();

    // 1. Registra la orden de compra.
    batch.set(orderRef, order.toMap());

    // 2. Descuenta la cantidad comprada del stock de cada producto del catálogo (omite diseños bajo demanda del Custom Lab).
    for (final item in cartItems) {
      if (item.product.id.startsWith('custom_')) continue;
      final productRef =
          _firestore.collection('products').doc(item.product.id);
      batch.update(productRef, {
        'stock': FieldValue.increment(-item.quantity),
      });
    }

    // Ejecuta todos los cambios juntos (si uno falla, no se aplica ninguno).
    await batch.commit();
    return orderRef.id;
  }

  /// Escucha en tiempo real los pedidos realizados por un comprador ordenados del más reciente al más antiguo.
  Stream<List<OrderModel>> getUserOrdersStream(String buyerId) {
    return _firestore
        .collection('orders')
        .where('buyerId', isEqualTo: buyerId)
        .snapshots()
        .map((snapshot) {
      final orders = snapshot.docs
          .map((doc) => OrderModel.fromMap(doc.id, doc.data()))
          .toList();
      orders.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return orders;
    });
  }
}
