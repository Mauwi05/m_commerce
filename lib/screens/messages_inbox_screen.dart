import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/order_model.dart';
import '../providers/auth_provider.dart';
import '../providers/locale_provider.dart';
import '../services/chat_service.dart';
import '../theme/app_theme.dart';
import '../widgets/payment_status_badge.dart';
import 'order_chat_screen.dart';

/// Bandeja unificada de mensajes donde el usuario consulta todos sus chats activos
/// tanto de compras realizadas como de ventas recibidas en su tienda.
class MessagesInboxScreen extends StatelessWidget {
  const MessagesInboxScreen({super.key});

  /// Formatea la fecha del último mensaje: muestra `HH:mm` si es hoy, o `dd/MM` si es de otro día.
  String _formatActivityTime(DateTime date) {
    final now = DateTime.now();
    final isToday = now.year == date.year &&
        now.month == date.month &&
        now.day == date.day;
    return isToday
        ? DateFormat('HH:mm').format(date)
        : DateFormat('dd/MM').format(date);
  }

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocaleProvider>();
    final user = context.watch<AuthProvider>().user;

    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: Text(loc.t('messages_title'))),
        body: const SizedBox.shrink(),
      );
    }

    final chatService = ChatService();

    return Scaffold(
      appBar: AppBar(
        title: Text(loc.t('messages_title')),
      ),
      body: StreamBuilder<List<OrderModel>>(
        stream: chatService.getUserConversationsStream(user.uid),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final conversations = snapshot.data ?? [];
          if (conversations.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.forum_outlined,
                      size: 56,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      loc.t('messages_empty_title'),
                      style: Theme.of(context).textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      loc.t('messages_empty_subtitle'),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            itemCount: conversations.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final order = conversations[index];
              // Determina si esta conversación tiene mensajes nuevos sin leer para el usuario actual.
              final isUnread = order.hasUnreadFor(user.uid);
              // Identifica si el usuario participa como Comprador o como Vendedor en este pedido.
              final isBuyer = order.buyerId == user.uid;
              // Nombre comercial de la tienda (si soy comprador) o del cliente (si soy vendedor).
              final counterparty = order.counterpartyName(
                user.uid,
                fallbackStore: loc.t('store_prefix'),
              );
              // Etiqueta traducida del rol ('Compra' o 'Venta') para distinguir el origen del chat.
              final roleLabel =
                  isBuyer ? loc.t('role_purchase') : loc.t('role_sale');
              // Hora o día de la última actividad registrada en esta conversación.
              final activityTime =
                  _formatActivityTime(order.lastMessageAt ?? order.createdAt);
              // Verifica si ya existe al menos un mensaje enviado dentro del pedido.
              final hasLastMsg = order.lastMessage != null &&
                  order.lastMessage!.trim().isNotEmpty;
              // Texto resumido de vista previa que aparece debajo del folio.
              final previewText = hasLastMsg
                  ? order.lastMessage!.trim()
                  : loc.t('no_messages_yet');
              // Indica si el último mensaje fue enviado por el propio usuario actual.
              final sentByMe = order.lastSenderId == user.uid && hasLastMsg;

              return GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => OrderChatScreen(order: order),
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: AppTheme.platinumCardDecoration(
                    radius: 20,
                    elevated: isUnread,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Avatar circular con indicador de rol (tienda o comprador) y punto de no leído
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: isBuyer
                                ? AppColors.primary
                                : AppColors.aiAccent,
                            child: Icon(
                              isBuyer
                                  ? Icons.storefront_rounded
                                  : Icons.shopping_bag_outlined,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                          if (isUnread)
                            Positioned(
                              right: -2,
                              top: -2,
                              child: Container(
                                width: 13,
                                height: 13,
                                decoration: BoxDecoration(
                                  color: AppColors.dropAccent,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    counterparty,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: isUnread
                                          ? FontWeight.w800
                                          : FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  activityTime,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: isUnread
                                        ? FontWeight.w800
                                        : FontWeight.w500,
                                    color: isUnread
                                        ? AppColors.aiAccent
                                        : AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.7),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '$roleLabel · #${order.shortFolio}',
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                PaymentStatusBadge(isPaid: order.isPaid),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                if (sentByMe) ...[
                                  const Icon(
                                    Icons.reply_rounded,
                                    size: 14,
                                    color: AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                Expanded(
                                  child: Text(
                                    previewText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: isUnread
                                          ? FontWeight.w700
                                          : FontWeight.w400,
                                      color: isUnread
                                          ? AppColors.textPrimary
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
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
    );
  }
}
