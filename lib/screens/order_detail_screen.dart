import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/order_model.dart';
import '../providers/auth_provider.dart';
import '../providers/locale_provider.dart';
import '../services/order_service.dart';
import '../theme/app_theme.dart';
import 'order_chat_screen.dart';

/// Pantalla de detalle completo de una compra o venta, con acceso directo al Chat en vivo
/// y confirmación de pago por transferencia para vendedores.
class OrderDetailScreen extends StatelessWidget {
  final OrderModel initialOrder;

  const OrderDetailScreen({super.key, required this.initialOrder});

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocaleProvider>();
    final currentUser = context.watch<AuthProvider>().user;
    final orderService = OrderService();
    final currencyFormat = NumberFormat.currency(
      locale: 'es_MX',
      symbol: '\$',
      decimalDigits: 0,
    );

    return StreamBuilder<OrderModel?>(
      stream: orderService.getOrderByIdStream(initialOrder.id),
      initialData: initialOrder,
      builder: (context, snapshot) {
        final order = snapshot.data ?? initialOrder;
        final isPaid = order.paymentStatus == 'paid';
        final isSellerViewing = currentUser != null &&
            currentUser.uid != order.buyerId &&
            order.sellerIds.contains(currentUser.uid);

        final shortId = order.id.length >= 8
            ? order.id.substring(0, 8).toUpperCase()
            : order.id.toUpperCase();
        final dateStr =
            DateFormat('dd/MM/yyyy · HH:mm').format(order.createdAt);

        return Scaffold(
          appBar: AppBar(
            title: Text(loc.t('order_detail_title')),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              // Resumen general del pedido
              Container(
                padding: const EdgeInsets.all(18),
                decoration: AppTheme.platinumCardDecoration(radius: 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '#$shortId',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: (isPaid ? Colors.green : Colors.orange)
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            isPaid
                                ? loc.t('status_paid')
                                : loc.t('status_pending'),
                            style: TextStyle(
                              color: isPaid ? Colors.green : Colors.orange[800],
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      dateStr,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (order.paymentDetails != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        '${loc.t('payment_method')}: ${order.paymentDetails}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                    if (order.transactionId != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${loc.t('tx_id_label')}: ${order.transactionId}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                    const Divider(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          loc.t('total'),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          '${currencyFormat.format(order.total)} MXN',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Artículos incluidos
              Text(
                loc.t('purchased_items'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              ...order.items.map((item) {
                final title = (item['title'] ?? '').toString();
                final storeName = (item['storeName'] ?? '').toString();
                final imageUrl = (item['imageUrl'] ?? '').toString();
                final size = item['selectedSize']?.toString();
                final qty = (item['quantity'] ?? 1) as int;
                final subtotal = ((item['subtotal'] ?? 0) as num).toDouble();

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: AppTheme.platinumCardDecoration(
                    radius: 18,
                    elevated: false,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: CachedNetworkImage(
                          imageUrl: imageUrl,
                          fit: BoxFit.cover,
                          memCacheWidth: 220,
                          errorWidget: (_, _, _) => const Icon(
                            Icons.image_not_supported_outlined,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              size != null && size.isNotEmpty
                                  ? '$storeName · ${loc.t('size_label')}: $size'
                                  : storeName,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${qty}x · ${currencyFormat.format(subtotal)} MXN',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),

              const SizedBox(height: 16),

              // Datos de entrega
              Container(
                padding: const EdgeInsets.all(18),
                decoration: AppTheme.platinumCardDecoration(
                  radius: 20,
                  elevated: false,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      loc.t('shipping_info'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(
                          Icons.person_outline,
                          size: 18,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${loc.t('buyer_label')}: ${order.buyerName}',
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.phone_outlined,
                          size: 18,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${loc.t('contact_phone')}: ${order.phone}',
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 18,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            order.shippingAddress,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Botón para abrir el Chat directo Comprador <-> Vendedor
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.aiAccent,
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => OrderChatScreen(order: order),
                    ),
                  );
                },
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                label: Text(
                  isSellerViewing
                      ? loc.t('chat_with_buyer')
                      : loc.t('chat_with_seller'),
                ),
              ),

              // Si es el vendedor y el pago sigue pendiente (transferencia), puede confirmarlo
              if (isSellerViewing && !isPaid) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.green[700],
                  ),
                  onPressed: () async {
                    await orderService.markOrderAsPaid(order.id);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(loc.t('payment_marked_paid'))),
                      );
                    }
                  },
                  icon: const Icon(Icons.check_circle_outline, size: 18),
                  label: Text(loc.t('mark_as_paid')),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
