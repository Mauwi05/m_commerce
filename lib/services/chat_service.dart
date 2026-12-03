import 'package:cloud_firestore/cloud_firestore.dart';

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
  // Fecha y hora de envío para ordenar la conversación y mostrar la hora (`HH:mm`).
  final DateTime createdAt;

  OrderMessageModel({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.text,
    this.isAuto = false,
    required this.createdAt,
  });

  factory OrderMessageModel.fromMap(String id, Map<String, dynamic> map) {
    return OrderMessageModel(
      id: id,
      senderId: map['senderId'] ?? '',
      senderName: map['senderName'] ?? 'Usuario',
      text: map['text'] ?? '',
      isAuto: map['isAuto'] ?? false,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}

/// Servicio en tiempo real para mensajería directa entre Comprador y Vendedor sobre un pedido.
class ChatService {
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

  /// Envía un nuevo mensaje al chat del pedido en Firestore.
  Future<void> sendMessage({
    required String orderId,
    required String senderId,
    required String senderName,
    required String text,
    bool isAuto = false,
  }) async {
    final clean = text.trim();
    if (clean.isEmpty) return;

    await _firestore
        .collection('orders')
        .doc(orderId)
        .collection('messages')
        .add({
      'senderId': senderId,
      'senderName': senderName,
      'text': clean,
      'isAuto': isAuto,
      'createdAt': Timestamp.fromDate(DateTime.now()),
    });
  }
}
