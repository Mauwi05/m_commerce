import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../config/admin_config.dart';
import '../models/order_model.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../providers/locale_provider.dart';
import '../services/chat_service.dart';
import '../theme/app_theme.dart';

/// Chat directo 1 a 1 en tiempo real entre el Comprador y el Vendedor dueño del producto
/// (o el perfil de Administrador cuando el artículo proviene del Estudio de Diseño 3D Custom Lab).
/// Incluye confirmación de envío (✓) y confirmación de lectura en vivo (✓✓).
class OrderChatScreen extends StatefulWidget {
  // Pedido individual del vendedor sobre el cual conversan ambas partes.
  final OrderModel order;

  const OrderChatScreen({super.key, required this.order});

  @override
  State<OrderChatScreen> createState() => _OrderChatScreenState();
}

class _OrderChatScreenState extends State<OrderChatScreen> {
  // Servicio conectado a la subcolección `orders/{id}/messages` en Firestore.
  final _chatService = ChatService();
  // Controlador de la caja de texto donde se escribe el mensaje nuevo.
  final _msgController = TextEditingController();
  // Controlador del scroll para desplazarse suavemente hacia el último mensaje enviado.
  final _scrollController = ScrollController();
  // Conjunto de IDs ya procesados como leídos en esta sesión para evitar escrituras repetidas.
  final Set<String> _markedReadIds = {};
  // Evita envíos duplicados si el usuario presiona varias veces seguidas el botón enviar.
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    // Al abrir la pantalla, limpia la alerta de no leído del pedido para el usuario/Admin actual.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final user = context.read<AuthProvider>().user;
      if (user != null) {
        _chatService.markMessagesAsRead(
          orderId: widget.order.id,
          readerIdentities: user.sellerIdentities,
        );
      }
    });
  }

  @override
  void dispose() {
    _msgController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// Determina si un mensaje fue enviado por el usuario actual (contemplando identidad de Admin en Custom Lab).
  bool _isSentByCurrentUser(OrderMessageModel msg, UserModel? currentUser) {
    if (currentUser == null) return false;
    if (msg.senderId == currentUser.uid) return true;
    // Si el Admin está atendiendo una venta del Custom Lab donde otro usuario es el comprador.
    if (currentUser.uid != widget.order.buyerId &&
        currentUser.sellerIdentities.contains(msg.senderId)) {
      return true;
    }
    return false;
  }

  /// Detecta mensajes entrantes aún no marcados como `isRead` y actualiza su visto (`✓✓`) en Firestore.
  void _syncReadReceipts(
    UserModel? currentUser,
    List<OrderMessageModel> messages,
  ) {
    if (currentUser == null || currentUser.sellerIdentities.isEmpty) return;

    final pendingIds = messages
        .where((m) =>
            !_isSentByCurrentUser(m, currentUser) &&
            !m.isRead &&
            !_markedReadIds.contains(m.id))
        .map((m) => m.id)
        .toList();

    if (pendingIds.isEmpty) return;
    _markedReadIds.addAll(pendingIds);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _chatService.markMessagesAsRead(
        orderId: widget.order.id,
        readerIdentities: currentUser.sellerIdentities,
      );
    });
  }

  /// Envía el mensaje escrito y notifica únicamente al vendedor dueño del producto (o al comprador).
  Future<void> _handleSend() async {
    final text = _msgController.text.trim();
    if (text.isEmpty || _isSending) return;

    final user = context.read<AuthProvider>().user;
    if (user == null) return;

    final isActingAsSeller = user.uid != widget.order.buyerId &&
        widget.order.belongsToSellerIds(user.sellerIdentities);

    // Si responde el Admin en un pedido del Custom Lab, firma con 'M-Commerce Lab'; si es vendedor, con su tienda.
    final String senderLabel;
    if (isActingAsSeller) {
      senderLabel = widget.order.sellerIds.contains(AdminConfig.customLabSellerId)
          ? AdminConfig.customLabStoreName
          : (user.storeName ?? user.name);
    } else {
      senderLabel = user.name;
    }

    setState(() => _isSending = true);
    _msgController.clear();

    try {
      await _chatService.sendMessage(
        orderId: widget.order.id,
        senderId: user.uid,
        senderName: senderLabel,
        text: text,
        recipientIds: widget.order.recipientIdsForSenderIds(
          user.sellerIdentities,
        ),
      );

      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 80,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocaleProvider>();
    final currentUser = context.watch<AuthProvider>().user;
    final shortId = widget.order.shortFolio;
    final counterparty = currentUser != null
        ? widget.order.counterpartyName(
            currentUser.uid,
            fallbackStore: loc.t('store_prefix'),
          )
        : '';
    final productSummary = widget.order.primaryProductTitle;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              counterparty.isNotEmpty
                  ? '$counterparty · #$shortId'
                  : '${loc.t('chat_title')} · #$shortId',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
            ),
            if (productSummary.isNotEmpty)
              Text(
                productSummary,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<OrderMessageModel>>(
              stream: _chatService.getOrderMessagesStream(widget.order.id),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final messages = snapshot.data ?? [];
                // Marca automáticamente como vistos los mensajes recibidos mientras el chat está abierto.
                _syncReadReceipts(currentUser, messages);

                if (messages.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.forum_outlined,
                            size: 48,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            loc.t('chat_empty'),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index];
                    final isMe = _isSentByCurrentUser(msg, currentUser);
                    final timeStr = DateFormat('HH:mm').format(msg.createdAt);

                    return Align(
                      alignment:
                          isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.78,
                        ),
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isMe
                              ? AppColors.primary
                              : AppColors.platinumLight,
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(18),
                            topRight: const Radius.circular(18),
                            bottomLeft: Radius.circular(isMe ? 18 : 4),
                            bottomRight: Radius.circular(isMe ? 4 : 18),
                          ),
                          border: isMe
                              ? null
                              : Border.all(color: AppColors.platinumBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (msg.isAuto)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.bolt_rounded,
                                      size: 13,
                                      color: isMe
                                          ? Colors.amberAccent
                                          : AppColors.aiAccent,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      loc.t('auto_notice_badge'),
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: isMe
                                            ? Colors.amberAccent
                                            : AppColors.aiAccent,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else if (!isMe)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 3),
                                child: Text(
                                  msg.senderName,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.aiAccent,
                                  ),
                                ),
                              ),
                            Text(
                              msg.text,
                              style: TextStyle(
                                color: isMe
                                    ? Colors.white
                                    : AppColors.textPrimary,
                                fontSize: 13.5,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 5),
                            // Pie de burbuja con hora y confirmación de Envío (✓) o Visto (✓✓)
                            Align(
                              alignment: Alignment.bottomRight,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    timeStr,
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: isMe
                                          ? Colors.white70
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                  if (isMe) ...[
                                    const SizedBox(width: 5),
                                    Icon(
                                      msg.isRead
                                          ? Icons.done_all_rounded
                                          : Icons.done_rounded,
                                      size: 15,
                                      color: msg.isRead
                                          ? const Color(0xFF38BDF8)
                                          : Colors.white70,
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      msg.isRead
                                          ? loc.t('msg_seen')
                                          : loc.t('msg_sent'),
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: msg.isRead
                                            ? const Color(0xFF38BDF8)
                                            : Colors.white70,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),

          // Barra inferior de escritura
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            decoration: const BoxDecoration(
              color: AppColors.background,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgController,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _handleSend(),
                      decoration: InputDecoration(
                        hintText: loc.t('chat_input_hint'),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: _isSending ? null : _handleSend,
                    icon: const Icon(
                      Icons.send_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
