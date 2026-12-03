import 'package:cloud_firestore/cloud_firestore.dart';

/// Modelo ligero para cada mensaje dentro del chat de un pedido (`orders/{orderId}/messages`).
class OrderMessageModel {
  final String id;
  final String senderId;
  final String senderName;
  final String text;
  final bool isAuto;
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
