import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m_commers/models/product_model.dart';
import 'package:m_commers/providers/cart_provider.dart';
import 'package:m_commers/providers/locale_provider.dart';
import 'package:m_commers/widgets/brand_app_bar_title.dart';

void main() {
  group('M-Commerce Core Logic & UI Tests', () {
    test('ProductModel.sortSizes orders sizes from XS/S to Oversize', () {
      final unordered = ['XL', 'M', 'Oversize', 'S', 'L'];
      expect(
        ProductModel.sortSizes(unordered),
        equals(['S', 'M', 'L', 'XL', 'Oversize']),
      );
    });

    test('CartProvider enforces stock limits and calculates totals', () {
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
      // Superar stock (2) debe rechazarse
      expect(cart.addItem(sampleProduct, size: 'M'), isFalse);
      expect(cart.itemCount, 2);
      expect(cart.totalAmount, 700);
    });

    test('LocaleProvider toggles between ES and EN dictionaries', () {
      final locale = LocaleProvider();
      expect(locale.languageCode, 'ES');
      expect(locale.t('nav_explore'), 'Explorar');

      locale.toggleLanguage();
      expect(locale.languageCode, 'EN');
      expect(locale.t('nav_explore'), 'Explore');
    });

    testWidgets('BrandAppBarTitle renders section title cleanly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: AppBar(
              title: const BrandAppBarTitle(title: 'M-COMMERCE'),
            ),
          ),
        ),
      );

      expect(find.text('M-COMMERCE'), findsOneWidget);
    });
  });
}
