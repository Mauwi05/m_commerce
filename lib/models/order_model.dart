import 'package:cloud_firestore/cloud_firestore.dart';

/// Modelo que representa una orden de compra registrada en la colección `orders` de Firestore.
class OrderModel {
  // ID único del documento generado por Firestore.
  final String id;
  // UID del usuario que realizó la compra.
  final String buyerId;
  // Nombre del comprador para mostrarlo al vendedor en su bandeja de ventas.
  final String buyerName;
  // Correo electrónico de contacto del comprador.
  final String buyerEmail;
  // Lista de UIDs de todos los vendedores cuyos productos forman parte de esta orden.
  // Permite filtrar `where('sellerIds', arrayContains: uid)` en Ventas Recibidas.
  final List<String> sellerIds;
  // Dirección física donde debe entregarse el paquete.
  final String shippingAddress;
  // Número telefónico de contacto para la entrega.
  final String phone;
  // Clave interna del método de pago elegido: `'paypal'`, `'card'` o `'transfer'`.
  final String paymentMethod;
  // Estado financiero del cobro: `'paid'` (liquidado) o `'pending'` (esperando transferencia).
  final String paymentStatus;
  // Folio o referencia devuelta por PayPal o por el procesador de tarjeta (opcional).
  final String? transactionId;
  // Descripción amigable del medio de pago (ej. `'PayPal Sandbox'` o `'Visa •••• 4242'`).
  final String? paymentDetails;
  // Lista de mapas con el detalle congelado de cada artículo comprado.
  final List<Map<String, dynamic>> items;
  // Monto total de la orden en pesos mexicanos ($MXN).
  final double total;
  // Estado logístico general de la orden (por defecto `'confirmed'`).
  final String status;
  // Fecha y hora exacta en que se confirmó el pedido.
  final DateTime createdAt;
  // Vista previa del último mensaje enviado en el chat del pedido (para la bandeja de entrada).
  final String? lastMessage;
  // UID del usuario que envió el último mensaje registrado en el chat.
  final String? lastSenderId;
  // Nombre visible de quien envió el último mensaje (comprador o tienda).
  final String? lastSenderName;
  // Fecha y hora del último mensaje para ordenar conversaciones recientes.
  final DateTime? lastMessageAt;
  // Lista de UIDs que tienen mensajes pendientes por leer en este pedido.
  final List<String> unreadBy;

  OrderModel({
    required this.id,
    required this.buyerId,
    required this.buyerName,
    required this.buyerEmail,
    this.sellerIds = const [],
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
    this.lastMessage,
    this.lastSenderId,
    this.lastSenderName,
    this.lastMessageAt,
    this.unreadBy = const [],
  });

  /// Propiedad calculada: devuelve `true` si el pago ya está acreditado.
  bool get isPaid => paymentStatus == 'paid';

  /// Propiedad calculada: recorta el ID de Firestore a 8 caracteres en mayúsculas como folio visual.
  String get shortFolio =>
      id.length >= 8 ? id.substring(0, 8).toUpperCase() : id.toUpperCase();

  /// Indica si el usuario `uid` tiene mensajes sin leer en esta conversación.
  bool hasUnreadFor(String uid) => unreadBy.contains(uid);

  /// Indica si cualquiera de las identidades de un usuario (ej. UID + Custom Lab Admin) tiene mensajes sin leer.
  bool hasUnreadForIds(List<String> ids) => ids.any(unreadBy.contains);

  /// Comprueba si el pedido pertenece a alguna de las identidades de vendedor proporcionadas.
  bool belongsToSellerIds(List<String> ids) => ids.any(sellerIds.contains);

  /// Devuelve los UIDs de los destinatarios que deben recibir notificación cuando `senderUid` envía un mensaje.
  List<String> recipientIdsFor(String senderUid) =>
      recipientIdsForSenderIds([senderUid]);

  /// Calcula los destinatarios excluyendo todas las identidades del remitente (soporta perfil Admin).
  List<String> recipientIdsForSenderIds(List<String> senderIds) {
    final participants = <String>{buyerId, ...sellerIds}
      ..removeWhere((id) => id.isEmpty || senderIds.contains(id));
    return participants.toList();
  }

  /// Nombre resumido del artículo principal de esta conversación para mostrarlo en la bandeja de mensajes.
  String get primaryProductTitle {
    if (items.isEmpty) return '';
    final firstTitle = (items.first['title'] ?? '').toString().trim();
    if (items.length <= 1) return firstTitle;
    return '$firstTitle (+${items.length - 1})';
  }

  /// URL de la miniatura del primer artículo de este pedido (opcional).
  String? get primaryProductImage {
    if (items.isEmpty) return null;
    final url = (items.first['imageUrl'] ?? '').toString().trim();
    return url.isNotEmpty ? url : null;
  }

  /// Obtiene el nombre de la contraparte en el chat según quién esté viendo la conversación.
  String counterpartyName(String currentUid, {String fallbackStore = 'Tienda'}) {
    if (currentUid == buyerId) {
      final stores = items
          .map((e) => (e['storeName'] ?? '').toString().trim())
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList();
      return stores.isNotEmpty ? stores.join(', ') : fallbackStore;
    }
    return buyerName.isNotEmpty ? buyerName : fallbackStore;
  }

  /// Serializa el pedido a un mapa listo para guardarse en Firestore.
  Map<String, dynamic> toMap() {
    return {
      'buyerId': buyerId,
      'buyerName': buyerName,
      'buyerEmail': buyerEmail,
      'sellerIds': sellerIds,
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
      if (lastMessage != null) 'lastMessage': lastMessage,
      if (lastSenderId != null) 'lastSenderId': lastSenderId,
      if (lastSenderName != null) 'lastSenderName': lastSenderName,
      if (lastMessageAt != null)
        'lastMessageAt': Timestamp.fromDate(lastMessageAt!),
      'unreadBy': unreadBy,
    };
  }

  /// Reconstruye un `OrderModel` desde Firestore manteniendo retrocompatibilidad con órdenes antiguas.
  factory OrderModel.fromMap(String id, Map<String, dynamic> map) {
    final parsedItems = List<Map<String, dynamic>>.from(map['items'] ?? []);
    final rawSellers = List<String>.from(map['sellerIds'] ?? []);
    // Si una orden antigua no tenía `sellerIds`, los extrae automáticamente desde sus `items`.
    final inferredSellers = rawSellers.isNotEmpty
        ? rawSellers
        : parsedItems
            .map((e) => (e['sellerId'] ?? '').toString())
            .where((s) => s.isNotEmpty)
            .toSet()
            .toList();

    return OrderModel(
      id: id,
      buyerId: map['buyerId'] ?? '',
      buyerName: map['buyerName'] ?? '',
      buyerEmail: map['buyerEmail'] ?? '',
      sellerIds: inferredSellers,
      shippingAddress: map['shippingAddress'] ?? '',
      phone: map['phone'] ?? '',
      paymentMethod: map['paymentMethod'] ?? 'card',
      paymentStatus: map['paymentStatus'] ?? 'pending',
      transactionId: map['transactionId'],
      paymentDetails: map['paymentDetails'],
      items: parsedItems,
      total: (map['total'] ?? 0).toDouble(),
      status: map['status'] ?? 'confirmed',
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      lastMessage: map['lastMessage'] as String?,
      lastSenderId: map['lastSenderId'] as String?,
      lastSenderName: map['lastSenderName'] as String?,
      lastMessageAt: (map['lastMessageAt'] as Timestamp?)?.toDate(),
      unreadBy: List<String>.from(map['unreadBy'] ?? []),
    );
  }
}
