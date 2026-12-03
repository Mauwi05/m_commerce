import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/order_model.dart';
import '../models/product_model.dart';
import '../providers/auth_provider.dart';
import '../providers/locale_provider.dart';
import '../services/order_service.dart';
import '../services/product_service.dart';
import '../theme/app_theme.dart';
import '../utils/currency_formatter.dart';
import '../widgets/brand_app_bar_title.dart';
import '../widgets/logout_button.dart';
import '../widgets/messages_action_icon.dart';
import '../widgets/payment_status_badge.dart';
import 'add_product_screen.dart';
import 'edit_profile_screen.dart';
import 'order_detail_screen.dart';

/// Pantalla de perfil donde el usuario edita sus datos, activa su tienda y gestiona publicaciones.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  /// Abre un diálogo para pedir el nombre de la tienda y activar el Modo Vendedor.
  void _showActivateSellerDialog(BuildContext context, LocaleProvider loc) {
    // Variable local sin TextEditingController para evitar fugas de memoria al cerrar el modal.
    String typedStoreName = '';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(loc.t('activate_seller')),
        content: TextField(
          autofocus: true,
          onChanged: (value) => typedStoreName = value.trim(),
          decoration: InputDecoration(
            hintText: loc.t('seller_dialog_hint'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(loc.t('cancel')),
          ),
          FilledButton(
            onPressed: () async {
              if (typedStoreName.isEmpty) return;
              Navigator.pop(ctx);
              await context
                  .read<AuthProvider>()
                  .activateSellerMode(typedStoreName);
            },
            child: Text(loc.t('activate_btn')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final loc = context.watch<LocaleProvider>();
    final user = authProvider.user;
    final productService = ProductService();
    final orderService = OrderService();

    if (user == null) return const SizedBox.shrink();

    return Scaffold(
      appBar: AppBar(
        title: BrandAppBarTitle(
          title: loc.t('profile_title'),
        ),
        actions: const [
          MessagesActionIcon(),
          LogoutButton(),
          SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: AppTheme.platinumCardDecoration(radius: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white,
                          width: 2,
                        ),
                      ),
                      child: CircleAvatar(
                        radius: 32,
                        backgroundColor: AppColors.primary,
                        backgroundImage: user.photoUrl != null
                            ? CachedNetworkImageProvider(user.photoUrl!)
                            : null,
                        child: user.photoUrl == null
                            ? Text(
                                user.name.isNotEmpty
                                    ? user.name[0].toUpperCase()
                                    : 'U',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                ),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user.name,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user.email,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: user.isSeller
                                      ? AppColors.primary
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  user.isSeller
                                      ? '${loc.t('store_prefix')}: ${user.storeName}'
                                      : loc.t('buyer'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: user.isSeller
                                        ? Colors.white
                                        : AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              // Insignia exclusiva visible únicamente en el perfil Administrador
                              if (user.isAdmin)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.aiAccent,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    loc.t('admin_badge'),
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: loc.t('edit_profile'),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white,
                        elevation: 1,
                      ),
                      icon: const Icon(
                        Icons.edit_outlined,
                        size: 20,
                        color: AppColors.textPrimary,
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const EditProfileScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
                if (user.bio != null && user.bio!.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      user.bio!,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),
          if (!user.isSeller)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: AppTheme.platinumCardDecoration(radius: 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    loc.t('seller_prompt_title'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(loc.t('seller_prompt_subtitle')),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => _showActivateSellerDialog(context, loc),
                    child: Text(loc.t('activate_seller')),
                  ),
                ],
              ),
            )
          else ...[
            FilledButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AddProductScreen()),
                );
              },
              icon: const Icon(Icons.add),
              label: Text(loc.t('publish_product')),
            ),
            const SizedBox(height: 28),
            Text(
              loc.t('my_listings'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            StreamBuilder<List<ProductModel>>(
              stream: productService.getSellerProductsStream(user.uid),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  );
                }

                final myProducts = snapshot.data ?? [];
                if (myProducts.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Text(loc.t('no_listings')),
                  );
                }

                return Column(
                  children: myProducts.map((product) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(12),
                      decoration: AppTheme.platinumCardDecoration(radius: 18),
                      child: Row(
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.white,
                                width: 1.5,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: CachedNetworkImage(
                              imageUrl: product.imageUrl,
                              width: 58,
                              height: 58,
                              fit: BoxFit.cover,
                              memCacheWidth: 200,
                              errorWidget: (_, _, _) => const SizedBox(
                                width: 58,
                                height: 58,
                                child: Icon(
                                  Icons.image_not_supported_outlined,
                                  color: AppColors.textSecondary,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  product.title,
                                  style:
                                      Theme.of(context).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${CurrencyFormatter.formatMxn(product.price)} · Stock: ${product.stock}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            style: IconButton.styleFrom(
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.8),
                            ),
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.redAccent,
                              size: 20,
                            ),
                            onPressed: () =>
                                productService.deleteProduct(product.id),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),

            // Bandeja de Ventas Recibidas (para atender transferencias y chatear con compradores)
            const SizedBox(height: 28),
            Text(
              loc.t('my_sales'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            StreamBuilder<List<OrderModel>>(
              stream: orderService.getSellerOrdersStream(user.sellerIdentities),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  );
                }

                final sales = snapshot.data ?? [];
                if (sales.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(loc.t('no_sales')),
                  );
                }

                return Column(
                  children: sales
                      .map(
                        (order) => _buildOrderCard(
                          context: context,
                          order: order,
                          loc: loc,
                          showBuyerName: true,
                        ),
                      )
                      .toList(),
                );
              },
            ),
          ],

          // Historial de compras en tiempo real (visible para compradores y vendedores)
          const SizedBox(height: 28),
          Text(
            loc.t('my_orders'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          StreamBuilder<List<OrderModel>>(
            stream: orderService.getUserOrdersStream(user.uid),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                );
              }

              final orders = snapshot.data ?? [];
              if (orders.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(loc.t('no_orders')),
                );
              }

              return Column(
                children: orders
                    .map(
                      (order) => _buildOrderCard(
                        context: context,
                        order: order,
                        loc: loc,
                      ),
                    )
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  /// Tarjeta interactiva de pedido (usada en Mis Compras y Ventas Recibidas) que abre `OrderDetailScreen`.
  Widget _buildOrderCard({
    required BuildContext context,
    required OrderModel order,
    required LocaleProvider loc,
    bool showBuyerName = false,
  }) {
    final shortId = order.shortFolio;
    final dateStr = DateFormat('dd/MM/yyyy · HH:mm').format(order.createdAt);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => OrderDetailScreen(initialOrder: order),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: AppTheme.platinumCardDecoration(radius: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Text(
                      '#$shortId',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
                PaymentStatusBadge(isPaid: order.isPaid),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '$dateStr · ${order.items.length} ${loc.t('items_count')}'
              '${order.paymentDetails != null ? ' · ${order.paymentDetails}' : ''}',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            if (showBuyerName) ...[
              const SizedBox(height: 4),
              Text(
                '${loc.t('buyer_label')}: ${order.buyerName}',
                style: const TextStyle(
                  fontSize: 12,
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
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    order.shippingAddress,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  CurrencyFormatter.formatMxn(order.total),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
