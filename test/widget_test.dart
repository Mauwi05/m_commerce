import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m_commers/config/admin_config.dart';
import 'package:m_commers/models/order_model.dart';
import 'package:m_commers/models/product_model.dart';
import 'package:m_commers/models/user_model.dart';
import 'package:m_commers/providers/cart_provider.dart';
import 'package:m_commers/providers/locale_provider.dart';
import 'package:m_commers/services/chat_service.dart';
import 'package:m_commers/utils/currency_formatter.dart';
import 'package:m_commers/utils/product_search_helper.dart';
import 'package:m_commers/widgets/brand_app_bar_title.dart';
import 'package:m_commers/widgets/cart_action_icon.dart';
import 'package:m_commers/widgets/language_toggle_button.dart';
import 'package:m_commers/widgets/payment_status_badge.dart';
import 'package:provider/provider.dart';

void main() {
  // Suite automatizada de pruebas unitarias y de widgets del proyecto M-Commerce.
  group('M-Commerce Unit & Widget Tests', () {
    // 1. Verifica que las tallas de ropa siempre se ordenen de menor a mayor (S -> Oversize).
    test('ProductModel.sortSizes orders sizes from XS/S to Oversize', () {
      final unordered = ['XL', 'M', 'Oversize', 'S', 'L'];
      expect(
        ProductModel.sortSizes(unordered),
        equals(['S', 'M', 'L', 'XL', 'Oversize']),
      );
    });

    // 2. Verifica separación por talla, tope máximo de stock y cálculo de total en CartProvider.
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

    // 3. Verifica inferencia de vendedores, estado de no leídos (`unreadBy`) y contraparte en OrderModel.
    test('OrderModel infers sellerIds, tracks unreadBy, and resolves recipients', () {
      final order = OrderModel.fromMap('abcdef123456', {
        'buyerId': 'buyer_1',
        'buyerName': 'Ana',
        'buyerEmail': 'ana@test.com',
        'shippingAddress': 'Av. Reforma 100',
        'phone': '5512345678',
        'paymentMethod': 'transfer',
        'paymentStatus': 'pending',
        'unreadBy': ['seller_a'],
        'lastMessage': 'Hola',
        'items': [
          {
            'productId': 'p1',
            'sellerId': 'seller_a',
            'storeName': 'Urban Shop',
            'subtotal': 350,
          },
          {
            'productId': 'p2',
            'sellerId': 'seller_b',
            'storeName': 'Tech MX',
            'subtotal': 500,
          },
        ],
        'total': 850,
      });

      expect(order.shortFolio, 'ABCDEF12');
      expect(order.isPaid, isFalse);
      expect(order.sellerIds, containsAll(['seller_a', 'seller_b']));
      expect(order.hasUnreadFor('seller_a'), isTrue);
      expect(order.hasUnreadFor('buyer_1'), isFalse);
      expect(
        order.recipientIdsFor('buyer_1'),
        containsAll(['seller_a', 'seller_b']),
      );
      expect(order.recipientIdsFor('seller_a'), contains('buyer_1'));
      expect(order.counterpartyName('buyer_1'), 'Urban Shop, Tech MX');
      expect(order.counterpartyName('seller_a'), 'Ana');
    });

    // Verifica que los pedidos del Custom Lab solo pertenezcan al perfil Admin y no a otros vendedores.
    test('Admin profile exclusively manages Custom Lab orders and chat recipients', () {
      final adminUser = UserModel.fromMap({
        'uid': 'uid_admin_real',
        'name': 'Admin',
        'email': AdminConfig.adminEmail,
      });
      final regularSeller = UserModel.fromMap({
        'uid': 'uid_vendedor_1',
        'name': 'Carlos',
        'email': 'carlos@tienda.com',
        'isSeller': true,
        'storeName': 'Tienda Carlos',
      });
      final customLabOrder = OrderModel.fromMap('ord_lab_01', {
        'buyerId': 'uid_comprador_1',
        'buyerName': 'Lucía',
        'buyerEmail': 'lucia@test.com',
        'sellerIds': [AdminConfig.customLabSellerId],
        'shippingAddress': 'Calle 10',
        'phone': '5500001111',
        'paymentMethod': 'transfer',
        'unreadBy': [AdminConfig.customLabSellerId],
        'items': [
          {
            'productId': 'custom_123',
            'title': 'Prenda Personalizada IA (Frente)',
            'sellerId': AdminConfig.customLabSellerId,
            'storeName': AdminConfig.customLabStoreName,
            'subtotal': 499,
          },
        ],
        'total': 499,
      });

      expect(adminUser.isAdmin, isTrue);
      expect(
        adminUser.sellerIdentities,
        containsAll(['uid_admin_real', AdminConfig.customLabSellerId]),
      );
      expect(
        customLabOrder.belongsToSellerIds(adminUser.sellerIdentities),
        isTrue,
      );
      expect(
        customLabOrder.belongsToSellerIds(regularSeller.sellerIdentities),
        isFalse,
      );
      expect(
        customLabOrder.hasUnreadForIds(adminUser.sellerIdentities),
        isTrue,
      );
      // Cuando el Admin responde, el único destinatario debe ser el comprador
      expect(
        customLabOrder.recipientIdsForSenderIds(adminUser.sellerIdentities),
        equals(['uid_comprador_1']),
      );
    });

    // 4. Verifica parseo de mensaje automático y banderas de confirmación (`✓` / `✓✓`) en OrderMessageModel.
    test('OrderMessageModel parses automated notice and read receipt state', () {
      final sentMsg = OrderMessageModel.fromMap('msg_1', {
        'senderId': 'buyer_1',
        'senderName': 'Ana',
        'text': '¿Me compartes tu CLABE?',
        'isAuto': true,
      });
      final seenMsg = OrderMessageModel.fromMap('msg_2', {
        'senderId': 'seller_1',
        'senderName': 'Urban Shop',
        'text': 'Claro, es 012180...',
        'isRead': true,
      });

      expect(sentMsg.isAuto, isTrue);
      expect(sentMsg.isRead, isFalse);
      expect(seenMsg.isRead, isTrue);
    });

    // 5. Verifica búsqueda sin acentos, coincidencias directas y artículos relacionados en ProductSearchHelper.
    test('ProductSearchHelper finds accent-normalized direct and related items', () {
      final catalog = [
        ProductModel(
          id: 'p_1',
          sellerId: 's_1',
          storeName: 'Urban MX',
          title: 'Playera Gráfica Negra',
          description: 'Algodón peinado',
          price: 399,
          category: 'ropa',
          imageUrl: 'https://example.com/1.png',
          stock: 5,
          createdAt: DateTime(2026, 1, 1),
        ),
        ProductModel(
          id: 'p_2',
          sellerId: 's_2',
          storeName: 'Street Lab',
          title: 'Hoodie Gris Platinado',
          description: 'Corte amplio',
          price: 699,
          category: 'ropa',
          imageUrl: 'https://example.com/2.png',
          stock: 3,
          createdAt: DateTime(2026, 1, 2),
        ),
        ProductModel(
          id: 'p_3',
          sellerId: 's_3',
          storeName: 'Tech Zone',
          title: 'Audífonos Inalámbricos',
          description: 'Cancelación de ruido',
          price: 1200,
          category: 'tecnologia',
          imageUrl: 'https://example.com/3.png',
          stock: 4,
          createdAt: DateTime(2026, 1, 3),
        ),
      ];

      // Búsqueda sin acento debe encontrar coincidencia directa y sugerir otro artículo de ropa como relacionado
      final res = ProductSearchHelper.searchWithRelated(
        allProducts: catalog,
        query: 'playera grafica',
      );
      expect(res.directMatches.map((e) => e.id), equals(['p_1']));
      expect(res.relatedMatches.map((e) => e.id), equals(['p_2']));

      // Artículos relacionados en detalle excluyen al producto actual
      final detailRelated =
          ProductSearchHelper.getRelatedForProduct(catalog[0], catalog);
      expect(detailRelated.map((e) => e.id), equals(['p_2']));
    });

    // 6. Verifica traducciones ES/EN de recuperación de contraseña, confirmaciones de chat y buscador.
    test('LocaleProvider translates password reset, chat receipts, and search in ES/EN', () {
      final locale = LocaleProvider();
      expect(locale.languageCode, 'ES');
      expect(locale.t('login_welcome'), 'Bienvenido');
      expect(locale.t('forgot_password'), '¿Olvidaste tu contraseña?');
      expect(locale.t('msg_seen'), 'Visto');
      expect(locale.t('related_items_title'), 'Artículos relacionados');

      locale.toggleLanguage();
      expect(locale.languageCode, 'EN');
      expect(locale.t('login_welcome'), 'Welcome');
      expect(locale.t('forgot_password'), 'Forgot password?');
      expect(locale.t('msg_seen'), 'Seen');
      expect(locale.t('related_items_title'), 'Related items');
    });

    // 7. Verifica que CurrencyFormatter formatee cantidades en pesos mexicanos con separador de miles.
    test('CurrencyFormatter formats Mexican Peso amounts consistently', () {
      expect(CurrencyFormatter.formatMxn(350), equals('\$350 MXN'));
      expect(CurrencyFormatter.formatMxn(1250), equals('\$1,250 MXN'));
    });

    // 8. Prueba de widgets: renderizado bilingüe de encabezado, botón de idioma e insignias de pago.
    testWidgets('BrandAppBarTitle, LanguageToggleButton and PaymentStatusBadge render localized text', (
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
                actions: const [LanguageToggleButton()],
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
      expect(find.text('ES'), findsOneWidget);
      expect(find.text('Pagado'), findsOneWidget);
      expect(find.text('Pago pendiente'), findsOneWidget);

      await tester.tap(find.byType(LanguageToggleButton));
      await tester.pump();

      expect(find.text('EN'), findsOneWidget);
      expect(find.text('Paid'), findsOneWidget);
      expect(find.text('Pending payment'), findsOneWidget);
    });

    // 9. Prueba de widgets: actualización reactiva del contador (`Badge`) en el ícono del carrito.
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
