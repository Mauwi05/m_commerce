import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/cart_item_model.dart';
import '../models/order_model.dart';

/// Servicio encargado de registrar compras, descontar stock y consultar pedidos de compradores y vendedores.
class OrderService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Crea el documento en `orders`, descuenta el inventario de cada artículo y opcionalmente
  /// registra el primer mensaje automático en la subcolección `messages` dentro del mismo lote.
  Future<String> createOrder({
    required OrderModel order,
    required List<CartItemModel> cartItems,
    String? initialAutoMessage,
  }) async {
    final batch = _firestore.batch();
    final orderRef = _firestore.collection('orders').doc();
    final orderData = order.toMap();
    final cleanAutoMsg = initialAutoMessage?.trim() ?? '';

    // Si incluye aviso automático de transferencia, prepara desde el inicio el resumen y alerta de no leído.
    if (cleanAutoMsg.isNotEmpty) {
      final nowTs = Timestamp.fromDate(DateTime.now());
      orderData['lastMessage'] = cleanAutoMsg;
      orderData['lastSenderId'] = order.buyerId;
      orderData['lastSenderName'] = order.buyerName;
      orderData['lastMessageAt'] = nowTs;
      orderData['unreadBy'] = order.recipientIdsFor(order.buyerId);

      final msgRef = orderRef.collection('messages').doc();
      batch.set(msgRef, {
        'senderId': order.buyerId,
        'senderName': order.buyerName,
        'text': cleanAutoMsg,
        'isAuto': true,
        'isRead': false,
        'createdAt': nowTs,
      });
    }

    // 1. Registra la orden de compra con sus metadatos iniciales de mensajería.
    batch.set(orderRef, orderData);

    // 2. Descuenta la cantidad comprada del stock de cada producto del catálogo (omite diseños bajo demanda del Custom Lab).
    for (final item in cartItems) {
      if (item.product.id.startsWith('custom_')) continue;
      final productRef =
          _firestore.collection('products').doc(item.product.id);
      batch.update(productRef, {
        'stock': FieldValue.increment(-item.quantity),
      });
    }

    await batch.commit();
    return orderRef.id;
  }

  /// Escucha un pedido individual en tiempo real (útil en Detalle de Compra).
  Stream<OrderModel?> getOrderByIdStream(String orderId) {
    return _firestore.collection('orders').doc(orderId).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) return null;
      return OrderModel.fromMap(doc.id, doc.data()!);
    });
  }

  /// Escucha en tiempo real las compras realizadas por un usuario (Comprador).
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

  /// Escucha en tiempo real las ventas recibidas por un vendedor (`sellerIds` contiene su UID).
  Stream<List<OrderModel>> getSellerOrdersStream(String sellerId) {
    return _firestore
        .collection('orders')
        .where('sellerIds', arrayContains: sellerId)
        .snapshots()
        .map((snapshot) {
      final orders = snapshot.docs
          .map((doc) => OrderModel.fromMap(doc.id, doc.data()))
          .toList();
      orders.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return orders;
    });
  }

  /// Permite al vendedor confirmar que recibió la transferencia bancaria del comprador.
  Future<void> markOrderAsPaid(String orderId) async {
    await _firestore.collection('orders').doc(orderId).update({
      'paymentStatus': 'paid',
    });
  }
}
