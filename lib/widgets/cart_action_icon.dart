import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/cart_provider.dart';
import '../providers/locale_provider.dart';
import '../screens/cart_screen.dart';
import '../theme/app_theme.dart';

/// Botón reutilizable del carrito con contador reactivo (`Badge`).
/// Aísla `context.watch<CartProvider>()` para no reconstruir pantallas completas al modificar el carrito.
class CartActionIcon extends StatelessWidget {
  const CartActionIcon({super.key});

  @override
  Widget build(BuildContext context) {
    // Cantidad total de unidades en el carrito para mostrar en el globo rojo (`Badge`).
    final cartCount = context.watch<CartProvider>().itemCount;
    // Texto de ayuda flotante traducido al mantener presionado el ícono.
    final tooltip = context.watch<LocaleProvider>().t('cart_title');

    return IconButton(
      tooltip: tooltip,
      icon: Badge(
        isLabelVisible: cartCount > 0,
        label: Text('$cartCount'),
        backgroundColor: AppColors.dropAccent,
        child: const Icon(Icons.shopping_bag_outlined),
      ),
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const CartScreen()),
        );
      },
    );
  }
}
