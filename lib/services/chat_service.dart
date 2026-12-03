import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/order_model.dart';

/// Modelo ligero para cada mensaje dentro del chat de un pedido (`orders/{orderId}/messages`).
class OrderMessageModel {
  // ID único del mensaje en Firestore.
  final String id;
  // UID del remitente (comprador o vendedor) para saber de qué lado alinear la burbuja.
  final String senderId;
  // Nombre o nombre de tienda que aparece arriba del mensaje recibido.
  final String senderName;
  // Contenido de texto del mensaje enviado.
  final String text;
  // `true` cuando fue generado automáticamente por el sistema al confirmar una transferencia.
  final bool isAuto;
  // Estado de lectura: `false` = Enviado (✓), `true` = Visto por la contraparte (✓✓).
  final bool isRead;
  // Fecha y hora de envío para ordenar la conversación y mostrar la hora (`HH:mm`).
  final DateTime createdAt;

  OrderMessageModel({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.text,
    this.isAuto = false,
    this.isRead = false,
    required this.createdAt,
  });

  factory OrderMessageModel.fromMap(String id, Map<String, dynamic> map) {
    return OrderMessageModel(
      id: id,
      senderId: map['senderId'] ?? '',
      senderName: map['senderName'] ?? 'Usuario',
      text: map['text'] ?? '',
      isAuto: map['isAuto'] ?? false,
      isRead: map['isRead'] ?? false,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}

/// Servicio en tiempo real para mensajería directa, confirmaciones de lectura (✓ / ✓✓)
/// y bandeja unificada de conversaciones entre Comprador y Vendedor.
class ChatService {
  // Instancia de Cloud Firestore para operar sobre `orders` y su subcolección `messages`.
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Devuelve el stream cronológico de mensajes de un pedido específico.
  Stream<List<OrderMessageModel>> getOrderMessagesStream(String orderId) {
    return _firestore
        .collection('orders')
        .doc(orderId)
        .collection('messages')
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => OrderMessageModel.fromMap(doc.id, doc.data()))
          .toList();
    });
  }

  /// Envía un mensaje nuevo en lote atómico: guarda la burbuja con `isRead: false`
  /// y actualiza el resumen de la orden (`lastMessage` y `unreadBy`) para disparar notificaciones.
  Future<void> sendMessage({
    required String orderId,
    required String senderId,
    required String senderName,
    required String text,
    List<String> recipientIds = const [],
    bool isAuto = false,
  }) async {
    final clean = text.trim();
    if (clean.isEmpty) return;

    final orderRef = _firestore.collection('orders').doc(orderId);
    final msgRef = orderRef.collection('messages').doc();
    final nowTs = Timestamp.fromDate(DateTime.now());
    final batch = _firestore.batch();

    batch.set(msgRef, {
      'senderId': senderId,
      'senderName': senderName,
      'text': clean,
      'isAuto': isAuto,
      'isRead': false,
      'createdAt': nowTs,
    });

    final Map<String, dynamic> orderUpdates = {
      'lastMessage': clean,
      'lastSenderId': senderId,
      'lastSenderName': senderName,
      'lastMessageAt': nowTs,
    };

    if (recipientIds.isNotEmpty) {
      orderUpdates['unreadBy'] = FieldValue.arrayUnion(recipientIds);
    }

    batch.update(orderRef, orderUpdates);
    await batch.commit();
  }

  /// Marca como vistos (`isRead: true`) los mensajes recibidos de la contraparte
  /// y retira todas las identidades del lector (`uid` + ID de Admin si aplica) de `unreadBy`.
  Future<void> markMessagesAsRead({
    required String orderId,
    required List<String> readerIdentities,
  }) async {
    final cleanIds =
        readerIdentities.where((id) => id.trim().isNotEmpty).toSet().toList();
    if (cleanIds.isEmpty) return;

    final orderRef = _firestore.collection('orders').doc(orderId);

    // Consulta de un solo campo (`isRead == false`) para no requerir índices compuestos en Firestore.
    final unreadSnap = await orderRef
        .collection('messages')
        .where('isRead', isEqualTo: false)
        .get();

    final incomingUnreadDocs = unreadSnap.docs
        .where((doc) => !cleanIds.contains((doc.data()['senderId'] ?? '')))
        .toList();

    final batch = _firestore.batch();
    batch.update(orderRef, {
      'unreadBy': FieldValue.arrayRemove(cleanIds),
    });

    for (final doc in incomingUnreadDocs) {
      batch.update(doc.reference, {'isRead': true});
    }

    await batch.commit();
  }

  /// Escucha todas las conversaciones donde el usuario participa como Comprador, como Vendedor
  /// del producto o como Administrador exclusivo del Custom Lab.
  Stream<List<OrderModel>> getUserConversationsStream({
    required String uid,
    required List<String> sellerIdentities,
  }) {
    if (uid.isEmpty && sellerIdentities.isEmpty) return Stream.value(const []);

    return _firestore.collection('orders').snapshots().map((snapshot) {
      final conversations = snapshot.docs
          .map((doc) => OrderModel.fromMap(doc.id, doc.data()))
          .where(
            (order) =>
                order.buyerId == uid ||
                order.belongsToSellerIds(sellerIdentities),
          )
          .toList();

      conversations.sort((a, b) {
        final dateA = a.lastMessageAt ?? a.createdAt;
        final dateB = b.lastMessageAt ?? b.createdAt;
        return dateB.compareTo(dateA);
      });

      return conversations;
    });
  }

  /// Devuelve en tiempo real el número de conversaciones sin leer para el badge del Header.
  Stream<int> getUnreadConversationsCountStream(List<String> readerIdentities) {
    final cleanIds =
        readerIdentities.where((id) => id.trim().isNotEmpty).toSet().toList();
    if (cleanIds.isEmpty) return Stream.value(0);

    return _firestore
        .collection('orders')
        .where('unreadBy', arrayContainsAny: cleanIds)
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }
}
