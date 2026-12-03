import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m_commers/models/order_model.dart';
import 'package:m_commers/models/product_model.dart';
import 'package:m_commers/providers/cart_provider.dart';
import 'package:m_commers/providers/locale_provider.dart';
import 'package:m_commers/services/chat_service.dart';
import 'package:m_commers/widgets/brand_app_bar_title.dart';
import 'package:m_commers/widgets/cart_action_icon.dart';
import 'package:m_commers/widgets/payment_status_badge.dart';
import 'package:provider/provider.dart';

void main() {
  group('M-Commerce Unit & Widget Tests', () {
    test('ProductModel.sortSizes orders sizes from XS/S to Oversize', () {
      final unordered = ['XL', 'M', 'Oversize', 'S', 'L'];
      expect(
        ProductModel.sortSizes(unordered),
        equals(['S', 'M', 'L', 'XL', 'Oversize']),
      );
    });

    test('CartProvider separates sizes, enforces stock limits, and computes total', () {
      final cart = CartProvider();
      final sampleProduct = ProductModel(
        id: 'prod_1',
        sellerId: 'seller_1',
        storeName: 'Demo Store',
        title: 'Playera Oversize',
        description: 'Algodón pesado',
        price: 350,
        category: 'ropa',
        imageUrl: 'https://example.com/shirt.png',
        stock: 2,
        sizes: ['M', 'Oversize'],
        createdAt: DateTime(2026, 1, 1),
      );

      expect(cart.addItem(sampleProduct, size: 'M'), isTrue);
      expect(cart.addItem(sampleProduct, size: 'M'), isTrue);
      // Superar stock disponible (2) en la misma talla debe rechazarse
      expect(cart.addItem(sampleProduct, size: 'M'), isFalse);

      // Otra talla distinta se registra como renglón independiente
      expect(cart.addItem(sampleProduct, size: 'Oversize'), isTrue);
      expect(cart.items.length, 2);
      expect(cart.itemCount, 3);
      expect(cart.totalAmount, 1050);
    });

    test('OrderModel infers sellerIds, computes shortFolio, and checks isPaid', () {
      final order = OrderModel.fromMap('abcdef123456', {
        'buyerId': 'buyer_1',
        'buyerName': 'Ana',
        'buyerEmail': 'ana@test.com',
        'shippingAddress': 'Av. Reforma 100',
        'phone': '5512345678',
        'paymentMethod': 'transfer',
        'paymentStatus': 'pending',
        'items': [
          {'productId': 'p1', 'sellerId': 'seller_a', 'subtotal': 350},
          {'productId': 'p2', 'sellerId': 'seller_b', 'subtotal': 500},
        ],
        'total': 850,
      });

      expect(order.shortFolio, 'ABCDEF12');
      expect(order.isPaid, isFalse);
      expect(order.sellerIds, containsAll(['seller_a', 'seller_b']));
    });

    test('OrderMessageModel parses automated transfer notification', () {
      final msg = OrderMessageModel.fromMap('msg_1', {
        'senderId': 'buyer_1',
        'senderName': 'Ana',
        'text': '¿Me compartes tu CLABE?',
        'isAuto': true,
      });

      expect(msg.isAuto, isTrue);
      expect(msg.senderName, 'Ana');
    });

    test('LocaleProvider uses "Bienvenido" / "Welcome" and toggles ES/EN', () {
      final locale = LocaleProvider();
      expect(locale.languageCode, 'ES');
      expect(locale.t('login_welcome'), 'Bienvenido');
      expect(locale.t('my_sales'), 'Ventas Recibidas');

      locale.toggleLanguage();
      expect(locale.languageCode, 'EN');
      expect(locale.t('login_welcome'), 'Welcome');
      expect(locale.t('my_sales'), 'Received Sales');
    });

    testWidgets('BrandAppBarTitle and PaymentStatusBadge render localized text', (
      WidgetTester tester,
    ) async {
      final localeProvider = LocaleProvider();

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: localeProvider,
          child: MaterialApp(
            home: Scaffold(
              appBar: AppBar(
                title: const BrandAppBarTitle(title: 'M-COMMERCE'),
              ),
              body: const Column(
                children: [
                  PaymentStatusBadge(isPaid: true),
                  PaymentStatusBadge(isPaid: false),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.text('M-COMMERCE'), findsOneWidget);
      expect(find.text('Pagado'), findsOneWidget);
      expect(find.text('Pago pendiente'), findsOneWidget);

      localeProvider.toggleLanguage();
      await tester.pump();

      expect(find.text('Paid'), findsOneWidget);
      expect(find.text('Pending payment'), findsOneWidget);
    });

    testWidgets('CartActionIcon displays live item count badge', (
      WidgetTester tester,
    ) async {
      final cartProvider = CartProvider();
      final product = ProductModel(
        id: 'p_10',
        sellerId: 's_1',
        storeName: 'Store',
        title: 'Gorra',
        description: 'Gorra negra',
        price: 250,
        category: 'accesorios',
        imageUrl: 'https://example.com/cap.png',
        stock: 5,
        createdAt: DateTime(2026, 1, 1),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: LocaleProvider()),
            ChangeNotifierProvider.value(value: cartProvider),
          ],
          child: MaterialApp(
            home: Scaffold(
              appBar: AppBar(actions: const [CartActionIcon()]),
            ),
          ),
        ),
      );

      cartProvider.addItem(product, quantity: 2);
      await tester.pump();

      expect(find.text('2'), findsOneWidget);
    });
  });
}
