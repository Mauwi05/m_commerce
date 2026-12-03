import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/order_model.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/locale_provider.dart';
import '../services/order_service.dart';
import '../services/paypal_service.dart';
import '../theme/app_theme.dart';
import '../widgets/payment_status_badge.dart';
import 'order_chat_screen.dart';

/// Pantalla de cierre de compra con soporte para PayPal Sandbox, tarjetas guardadas
/// de forma segura en Firestore, transferencia y pago contra entrega.
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  // Llave del formulario para validar que dirección y teléfono no vayan vacíos.
  final _formKey = GlobalKey<FormState>();
  // Servicios para guardar el pedido atómico, procesar PayPal y leer tarjetas guardadas.
  final _orderService = OrderService();
  final _paypalService = PayPalService();
  final _firestore = FirebaseFirestore.instance;

  // Controladores autocompletados con la dirección y teléfono guardados en el perfil del usuario.
  late final TextEditingController _addressController;
  late final TextEditingController _phoneController;

  // Método de pago elegido actualmente ('paypal', 'card' o 'transfer').
  String _paymentMethod = 'paypal';
  // Indica si se está creando/verificando la orden para deshabilitar el botón y mostrar carga.
  bool _isProcessing = false;

  // Lista de tarjetas enmascaradas descargadas desde `users/{uid}/cards`.
  List<Map<String, dynamic>> _savedCards = [];
  // ID del documento de la tarjeta seleccionada cuando `_paymentMethod == 'card'`.
  String? _selectedCardId;
  // Indica si aún se están consultando las tarjetas guardadas en Firestore.
  bool _loadingCards = true;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    _addressController = TextEditingController(text: user?.address ?? '');
    _phoneController = TextEditingController(text: user?.phone ?? '');
    _loadSavedCards();
  }

  @override
  void dispose() {
    _addressController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  /// Carga las tarjetas tokenizadas/enmascaradas del usuario desde `users/{uid}/cards`.
  Future<void> _loadSavedCards() async {
    final uid = context.read<AuthProvider>().user?.uid;
    if (uid == null) {
      if (mounted) setState(() => _loadingCards = false);
      return;
    }

    try {
      final snap = await _firestore
          .collection('users')
          .doc(uid)
          .collection('cards')
          .get();

      final cards = snap.docs.map((doc) {
        final data = doc.data();
        return {'id': doc.id, ...data};
      }).toList();

      if (mounted) {
        setState(() {
          _savedCards = cards;
          if (cards.isNotEmpty && _selectedCardId == null) {
            _selectedCardId = cards.first['id'] as String;
          }
          _loadingCards = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingCards = false);
    }
  }

  /// Identifica la red de la tarjeta según su primer dígito (BIN).
  String _detectCardBrand(String number) {
    if (number.startsWith('4')) return 'Visa';
    if (number.startsWith('5') || number.startsWith('2')) return 'Mastercard';
    if (number.startsWith('3')) return 'Amex';
    return 'Tarjeta';
  }

  /// Abre un panel inferior para registrar una tarjeta guardando únicamente metadatos no sensibles.
  Future<void> _showAddCardSheet() async {
    final loc = context.read<LocaleProvider>();
    final uid = context.read<AuthProvider>().user?.uid;
    if (uid == null) return;

    final cardFormKey = GlobalKey<FormState>();
    final holderCtrl = TextEditingController();
    final numberCtrl = TextEditingController();
    final expiryCtrl = TextEditingController();
    final cvvCtrl = TextEditingController();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Form(
          key: cardFormKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                loc.t('add_card'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: holderCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  hintText: loc.t('card_holder'),
                  prefixIcon: const Icon(Icons.person_outline),
                ),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Requerido' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: numberCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(16),
                ],
                decoration: InputDecoration(
                  hintText: loc.t('card_number'),
                  prefixIcon: const Icon(Icons.credit_card),
                ),
                validator: (v) =>
                    v == null || v.length < 15 ? 'Ingresa 16 dígitos' : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: expiryCtrl,
                      keyboardType: TextInputType.datetime,
                      inputFormatters: [LengthLimitingTextInputFormatter(5)],
                      decoration: InputDecoration(
                        hintText: loc.t('card_expiry'),
                      ),
                      validator: (v) {
                        if (v == null || !RegExp(r'^\d{2}/\d{2}$').hasMatch(v)) {
                          return 'Ej. 08/28';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: cvvCtrl,
                      keyboardType: TextInputType.number,
                      obscureText: true,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(4),
                      ],
                      decoration: InputDecoration(
                        hintText: loc.t('card_cvv'),
                      ),
                      validator: (v) =>
                          v == null || v.length < 3 ? '3-4 dígitos' : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () async {
                  if (!cardFormKey.currentState!.validate()) return;

                  final digits = numberCtrl.text.trim();
                  final brand = _detectCardBrand(digits);
                  final last4 = digits.substring(digits.length - 4);

                  // Solo guardamos metadatos seguros (nunca número completo ni CVV)
                  final docRef = await _firestore
                      .collection('users')
                      .doc(uid)
                      .collection('cards')
                      .add({
                    'brand': brand,
                    'last4': last4,
                    'expiry': expiryCtrl.text.trim(),
                    'holderName': holderCtrl.text.trim(),
                    'createdAt': FieldValue.serverTimestamp(),
                  });

                  if (ctx.mounted) Navigator.pop(ctx);
                  if (!mounted) return;
                  setState(() => _selectedCardId = docRef.id);
                  await _loadSavedCards();
                },
                child: Text(loc.t('save_card')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Ejecuta el cobro según el método elegido y registra la orden atómica en Firestore.
  Future<void> _confirmOrder() async {
    if (!_formKey.currentState!.validate()) return;

    final user = context.read<AuthProvider>().user;
    final cart = context.read<CartProvider>();
    final loc = context.read<LocaleProvider>();

    if (user == null || cart.isEmpty) return;

    if (_paymentMethod == 'card' && _selectedCardId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(loc.t('select_card_required')),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    setState(() => _isProcessing = true);

    try {
      String paymentStatus = 'pending';
      String? transactionId;
      String? paymentDetails;

      if (_paymentMethod == 'paypal') {
        final init = await _paypalService.createOrder(
          amountMxn: cart.totalAmount,
        );

        await launchUrl(
          Uri.parse(init.approveUrl),
          mode: kIsWeb
              ? LaunchMode.externalApplication
              : LaunchMode.inAppBrowserView,
        );

        if (!mounted) return;
        setState(() => _isProcessing = false);

        final captureResult = await _showPayPalVerificationDialog(init, loc);
        if (captureResult == null || !captureResult.isCompleted) {
          return;
        }

        setState(() => _isProcessing = true);
        paymentStatus = 'paid';
        transactionId = captureResult.transactionId;
        paymentDetails = 'PayPal Sandbox';
      } else if (_paymentMethod == 'card') {
        final selectedCard = _savedCards.firstWhere(
          (c) => c['id'] == _selectedCardId,
        );
        paymentStatus = 'paid';
        transactionId =
            'CARD-${DateTime.now().millisecondsSinceEpoch.toString().substring(5)}';
        paymentDetails = '${selectedCard['brand']} •••• ${selectedCard['last4']}';
      } else {
        paymentStatus = 'pending';
        paymentDetails = loc.t('pay_transfer');
      }

      final cartItems = List.of(cart.items);
      final sellerIds = cartItems
          .map((item) => item.product.sellerId)
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList();

      final order = OrderModel(
        id: '',
        buyerId: user.uid,
        buyerName: user.name,
        buyerEmail: user.email,
        sellerIds: sellerIds,
        shippingAddress: _addressController.text.trim(),
        phone: _phoneController.text.trim(),
        paymentMethod: _paymentMethod,
        paymentStatus: paymentStatus,
        transactionId: transactionId,
        paymentDetails: paymentDetails,
        items: cartItems.map((item) => item.toOrderItemMap()).toList(),
        total: cart.totalAmount,
        createdAt: DateTime.now(),
      );

      final orderId = await _orderService.createOrder(
        order: order,
        cartItems: cartItems,
        initialAutoMessage: _paymentMethod == 'transfer'
            ? loc.t('transfer_auto_msg')
            : null,
      );

      final createdOrder = OrderModel(
        id: orderId,
        buyerId: order.buyerId,
        buyerName: order.buyerName,
        buyerEmail: order.buyerEmail,
        sellerIds: order.sellerIds,
        shippingAddress: order.shippingAddress,
        phone: order.phone,
        paymentMethod: order.paymentMethod,
        paymentStatus: order.paymentStatus,
        transactionId: order.transactionId,
        paymentDetails: order.paymentDetails,
        items: order.items,
        total: order.total,
        createdAt: order.createdAt,
      );

      cart.clearCart();

      if (!mounted) return;
      await _showSuccessDialog(
        order: createdOrder,
        loc: loc,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al procesar el pago: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  /// Diálogo para verificar y capturar en tiempo real la aprobación del cobro en PayPal Sandbox.
  Future<PayPalCaptureResult?> _showPayPalVerificationDialog(
    PayPalOrderInit init,
    LocaleProvider loc,
  ) async {
    bool verifying = false;

    return showDialog<PayPalCaptureResult?>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(loc.t('paypal_dialog_title')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(loc.t('paypal_dialog_body')),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () => launchUrl(
                  Uri.parse(init.approveUrl),
                  mode: kIsWeb
                      ? LaunchMode.externalApplication
                      : LaunchMode.inAppBrowserView,
                ),
                icon: const Icon(Icons.open_in_new, size: 16),
                label: Text(loc.t('paypal_reopen')),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: verifying ? null : () => Navigator.pop(ctx, null),
              child: Text(loc.t('cancel')),
            ),
            FilledButton(
              onPressed: verifying
                  ? null
                  : () async {
                      setDialogState(() => verifying = true);
                      final result =
                          await _paypalService.captureOrder(init.orderId);
                      if (!ctx.mounted) return;

                      if (result.isCompleted) {
                        Navigator.pop(ctx, result);
                      } else {
                        setDialogState(() => verifying = false);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(loc.t('paypal_not_completed')),
                              backgroundColor: Colors.redAccent,
                            ),
                          );
                        }
                      }
                    },
              child: verifying
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(loc.t('paypal_verify_btn')),
            ),
          ],
        ),
      ),
    );
  }

  /// Muestra el comprobante final diferenciando pagos liquidados (`paid`) de pendientes (`pending`)
  /// y ofrece acceso inmediato al chat con el vendedor para coordinar transferencia o entrega.
  Future<void> _showSuccessDialog({
    required OrderModel order,
    required LocaleProvider loc,
  }) async {
    final isPaid = order.isPaid;
    final transactionId = order.transactionId;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        title: Column(
          children: [
            Icon(
              isPaid ? Icons.check_circle_rounded : Icons.schedule_rounded,
              color: isPaid ? Colors.green : Colors.orange,
              size: 54,
            ),
            const SizedBox(height: 12),
            Text(
              loc.t('order_success_title'),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              loc.t('order_success_message'),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            PaymentStatusBadge(isPaid: isPaid, fontSize: 12),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.platinumLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(
                    '${loc.t('order_id_label')}: #${order.shortFolio}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                  if (transactionId != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      '${loc.t('tx_id_label')}: $transactionId',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        actions: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.aiAccent,
                ),
                onPressed: () {
                  final nav = Navigator.of(context);
                  Navigator.of(ctx).pop();
                  nav.popUntil((route) => route.isFirst);
                  nav.push(
                    MaterialPageRoute(
                      builder: (_) => OrderChatScreen(order: order),
                    ),
                  );
                },
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                label: Text(loc.t('open_seller_chat')),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).popUntil((route) => route.isFirst);
                },
                child: Text(loc.t('back_to_store')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final loc = context.watch<LocaleProvider>();

    final currencyFormat = NumberFormat.currency(
      locale: 'es_MX',
      symbol: '\$',
      decimalDigits: 0,
    );

    final paymentOptions = [
      {
        'id': 'paypal',
        'label': loc.t('pay_paypal'),
        'icon': Icons.account_balance_wallet_outlined,
      },
      {
        'id': 'card',
        'label': loc.t('pay_card'),
        'icon': Icons.credit_card,
      },
      {
        'id': 'transfer',
        'label': loc.t('pay_transfer'),
        'icon': Icons.account_balance_outlined,
      },
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(loc.t('checkout_title')),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                loc.t('shipping_info'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _addressController,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: loc.t('shipping_address'),
                  prefixIcon: const Icon(Icons.location_on_outlined),
                ),
                validator: (v) => v == null || v.trim().isEmpty
                    ? loc.t('address_required')
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  hintText: loc.t('phone'),
                  prefixIcon: const Icon(Icons.phone_outlined),
                ),
                validator: (v) => v == null || v.trim().isEmpty
                    ? loc.t('phone_required')
                    : null,
              ),
              const SizedBox(height: 26),
              Text(
                loc.t('payment_method'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              ...paymentOptions.map((option) {
                final id = option['id'] as String;
                final isSelected = _paymentMethod == id;

                return GestureDetector(
                  onTap: () => setState(() => _paymentMethod = id),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.platinumLight,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.platinumBorder,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          option['icon'] as IconData,
                          color: isSelected
                              ? Colors.white
                              : AppColors.textPrimary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            option['label'] as String,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: isSelected
                                  ? Colors.white
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ),
                        Icon(
                          isSelected
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                          color: isSelected
                              ? Colors.white
                              : AppColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                );
              }),

              // Selector y botón de Agregar tarjeta cuando elige "Tarjeta"
              if (_paymentMethod == 'card') ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: AppTheme.platinumCardDecoration(
                    radius: 18,
                    elevated: false,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        loc.t('saved_cards'),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      if (_loadingCards)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(8),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      else
                        ..._savedCards.map((card) {
                          final isCardSelected = _selectedCardId == card['id'];
                          return GestureDetector(
                            onTap: () => setState(
                              () => _selectedCardId = card['id'] as String,
                            ),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isCardSelected
                                      ? AppColors.primary
                                      : AppColors.platinumBorder,
                                  width: isCardSelected ? 1.8 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.credit_card, size: 20),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      '${card['brand']} •••• ${card['last4']}  (${card['expiry']})',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  if (isCardSelected)
                                    const Icon(
                                      Icons.check_circle,
                                      color: AppColors.primary,
                                      size: 18,
                                    ),
                                ],
                              ),
                            ),
                          );
                        }),
                      OutlinedButton.icon(
                        onPressed: _showAddCardSheet,
                        icon: const Icon(Icons.add, size: 18),
                        label: Text(loc.t('add_card')),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],

              // Aviso automático al vendedor cuando se selecciona Transferencia bancaria
              if (_paymentMethod == 'transfer') ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.aiAccent.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.aiAccent.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.chat_bubble_outline_rounded,
                        color: AppColors.aiAccent,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          loc.t('transfer_chat_notice'),
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 12.5,
                            height: 1.4,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],

              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: AppTheme.platinumCardDecoration(radius: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      loc.t('order_summary'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    ...cart.items.map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${item.quantity}x ${item.product.title}'
                                '${item.selectedSize != null ? ' (${item.selectedSize})' : ''}',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              '${currencyFormat.format(item.subtotal)} MXN',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Divider(height: 22),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          loc.t('total'),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          '${currencyFormat.format(cart.totalAmount)} MXN',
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
              FilledButton(
                onPressed: _isProcessing ? null : _confirmOrder,
                child: _isProcessing
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(loc.t('confirm_order')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
