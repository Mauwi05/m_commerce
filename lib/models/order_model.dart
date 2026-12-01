import 'package:cloud_firestore/cloud_firestore.dart';

/// Modelo de pedido confirmado almacenado en la colección `orders` de Firestore.
class OrderModel {
  final String id;
  final String buyerId;
  final String buyerName;
  final String buyerEmail;
  final String shippingAddress;
  final String phone;
  final String paymentMethod; // 'paypal', 'card', 'transfer', 'cash'
  final String paymentStatus; // 'paid', 'pending', 'failed'
  final String? transactionId;
  final String? paymentDetails; // Ej. 'PayPal Sandbox' o 'Visa •••• 4242'
  final List<Map<String, dynamic>> items;
  final double total;
  final String status;
  final DateTime createdAt;

  OrderModel({
    required this.id,
    required this.buyerId,
    required this.buyerName,
    required this.buyerEmail,
    required this.shippingAddress,
    required this.phone,
    required this.paymentMethod,
    this.paymentStatus = 'pending',
    this.transactionId,
    this.paymentDetails,
    required this.items,
    required this.total,
    this.status = 'confirmed',
    required this.createdAt,
  });

  /// Convierte el pedido a mapa para guardarlo en Firestore.
  Map<String, dynamic> toMap() {
    return {
      'buyerId': buyerId,
      'buyerName': buyerName,
      'buyerEmail': buyerEmail,
      'shippingAddress': shippingAddress,
      'phone': phone,
      'paymentMethod': paymentMethod,
      'paymentStatus': paymentStatus,
      'transactionId': transactionId,
      'paymentDetails': paymentDetails,
      'items': items,
      'total': total,
      'status': status,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  /// Reconstruye un `OrderModel` a partir de un documento de Firestore.
  factory OrderModel.fromMap(String id, Map<String, dynamic> map) {
    return OrderModel(
      id: id,
      buyerId: map['buyerId'] ?? '',
      buyerName: map['buyerName'] ?? '',
      buyerEmail: map['buyerEmail'] ?? '',
      shippingAddress: map['shippingAddress'] ?? '',
      phone: map['phone'] ?? '',
      paymentMethod: map['paymentMethod'] ?? 'card',
      paymentStatus: map['paymentStatus'] ?? 'pending',
      transactionId: map['transactionId'],
      paymentDetails: map['paymentDetails'],
      items: List<Map<String, dynamic>>.from(map['items'] ?? []),
      total: (map['total'] ?? 0).toDouble(),
      status: map['status'] ?? 'confirmed',
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
