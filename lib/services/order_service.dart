import 'package:cloud_firestore/cloud_firestore.dart';
import '../config/admin_config.dart';
import '../models/cart_item_model.dart';
import '../models/order_model.dart';

/// Servicio encargado de registrar compras separadas por vendedor, descontar stock
/// y consultar pedidos de compradores, vendedores y del Administrador del Custom Lab.
class OrderService {
  // Instancia de Cloud Firestore para operar en lotes atómicos (`WriteBatch`).
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Agrupa los artículos del carrito por `sellerId` y crea en un único lote atómico
  /// una orden independiente por cada vendedor (y una exclusiva hacia el Admin para el Custom Lab).
  /// Así cada chat y confirmación de pago queda ligado estrictamente al vendedor dueño del producto.
  Future<List<OrderModel>> createOrdersBySeller({
    required String buyerId,
    required String buyerName,
    required String buyerEmail,
    required List<String> buyerIdentities,
    required String shippingAddress,
    required String phone,
    required String paymentMethod,
    required String paymentStatus,
    String? transactionId,
    String? paymentDetails,
    required List<CartItemModel> cartItems,
    String? initialAutoMessage,
  }) async {
    final batch = _firestore.batch();
    final cleanAutoMsg = initialAutoMessage?.trim() ?? '';
    final now = DateTime.now();
    final nowTs = Timestamp.fromDate(now);

    // 1. Agrupa los renglones del carrito según el vendedor dueño de cada producto.
    final Map<String, List<CartItemModel>> itemsBySeller = {};
    for (final item in cartItems) {
      final resolvedSellerId = item.product.id.startsWith('custom_')
          ? AdminConfig.customLabSellerId
          : (item.product.sellerId.isNotEmpty
              ? item.product.sellerId
              : AdminConfig.customLabSellerId);
      itemsBySeller.putIfAbsent(resolvedSellerId, () => []).add(item);

      // Descuenta stock únicamente a productos reales del catálogo (omite prendas bajo demanda `custom_`).
      if (!item.product.id.startsWith('custom_')) {
        final productRef =
            _firestore.collection('products').doc(item.product.id);
        batch.update(productRef, {
          'stock': FieldValue.increment(-item.quantity),
        });
      }
    }

    // 2. Genera un documento `orders/{id}` y chat independiente para cada vendedor involucrado.
    final List<OrderModel> createdOrders = [];

    itemsBySeller.forEach((sellerId, sellerCartItems) {
      final orderRef = _firestore.collection('orders').doc();
      final serializedItems =
          sellerCartItems.map((i) => i.toOrderItemMap()).toList();
      final sellerSubtotal = sellerCartItems.fold<double>(
        0.0,
        (acc, item) => acc + item.subtotal,
      );

      // Destinatario del aviso inicial (el vendedor del producto, salvo auto-compra de prueba).
      final recipients = <String>{sellerId}
        ..removeWhere((id) => id.isEmpty || buyerIdentities.contains(id));
      final recipientList = recipients.toList();

      final sellerOrder = OrderModel(
        id: orderRef.id,
        buyerId: buyerId,
        buyerName: buyerName,
        buyerEmail: buyerEmail,
        sellerIds: [sellerId],
        shippingAddress: shippingAddress,
        phone: phone,
        paymentMethod: paymentMethod,
        paymentStatus: paymentStatus,
        transactionId: transactionId,
        paymentDetails: paymentDetails,
        items: serializedItems,
        total: sellerSubtotal,
        createdAt: now,
        lastMessage: cleanAutoMsg.isNotEmpty ? cleanAutoMsg : null,
        lastSenderId: cleanAutoMsg.isNotEmpty ? buyerId : null,
        lastSenderName: cleanAutoMsg.isNotEmpty ? buyerName : null,
        lastMessageAt: cleanAutoMsg.isNotEmpty ? now : null,
        unreadBy: cleanAutoMsg.isNotEmpty ? recipientList : const [],
      );

      batch.set(orderRef, sellerOrder.toMap());

      if (cleanAutoMsg.isNotEmpty) {
        final msgRef = orderRef.collection('messages').doc();
        batch.set(msgRef, {
          'senderId': buyerId,
          'senderName': buyerName,
          'text': cleanAutoMsg,
          'isAuto': true,
          'isRead': false,
          'createdAt': nowTs,
        });
      }

      createdOrders.add(sellerOrder);
    });

    await batch.commit();
    return createdOrders;
  }

  /// Escucha un pedido individual en tiempo real (útil en Detalle de Compra/Venta).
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

  /// Escucha en tiempo real las ventas recibidas por un vendedor (y las del Custom Lab si es Admin).
  Stream<List<OrderModel>> getSellerOrdersStream(
    List<String> sellerIdentities,
  ) {
    final cleanIds =
        sellerIdentities.where((id) => id.trim().isNotEmpty).toSet().toList();
    if (cleanIds.isEmpty) return Stream.value(const []);

    return _firestore
        .collection('orders')
        .where('sellerIds', arrayContainsAny: cleanIds)
        .snapshots()
        .map((snapshot) {
      final orders = snapshot.docs
          .map((doc) => OrderModel.fromMap(doc.id, doc.data()))
          .toList();
      orders.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return orders;
    });
  }

  /// Permite al vendedor (o al Admin en pedidos del Custom Lab) confirmar el pago recibido.
  Future<void> markOrderAsPaid(String orderId) async {
    await _firestore.collection('orders').doc(orderId).update({
      'paymentStatus': 'paid',
    });
  }
}
