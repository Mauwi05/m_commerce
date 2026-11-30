# Módulo 08: Detalle de Producto, Carrito y Checkout

## ¿Qué hace y para qué sirve?
Implementa el flujo completo de compra del Marketplace: consulta detallada de cada artículo con selección de talla, gestión reactiva del carrito validando el stock disponible en tiempo real y finalización de compra registrando el pedido en Cloud Firestore mientras descuenta el inventario de forma atómica.

## Archivos involucrados

| Archivo | Propósito |
| :--- | :--- |
| `lib/models/cart_item_model.dart` | Representa un renglón del carrito (`product`, `selectedSize`, `quantity`), calcula `subtotal` y serializa el ítem para la orden (`toOrderItemMap`). |
| `lib/models/order_model.dart` | Estructura de un pedido en la colección `orders` de Firestore (datos del comprador, dirección, teléfono, método de pago, lista de artículos, total y estado). |
| `lib/providers/cart_provider.dart` | `ChangeNotifier` que administra los artículos del carrito indexados por `producto + talla` y evita superar el stock disponible. |
| `lib/services/order_service.dart` | Crea órdenes y descuenta inventario en una sola transacción por lotes (`WriteBatch`) en Firestore; provee stream de pedidos del comprador. |
| `lib/screens/product_detail_screen.dart` | Pantalla de detalle en acabado platinado con selector de talla, indicador de stock, contador de carrito y barra inferior fija. |
| `lib/screens/cart_screen.dart` | Pantalla de carrito con control de cantidades (`-` / `+`), subtotales en `$MXN` y botón hacia el pago. |
| `lib/screens/checkout_screen.dart` | Formulario de entrega autocompletado con datos del perfil, método de pago, resumen final y diálogo de confirmación con folio. |

## Funcionamiento interno
1. **Agrupación por talla (`CartItemModel.key` y `CartProvider`)**:
   - Cada artículo usa la llave `${product.id}_${selectedSize ?? 'default'}`. Así, una misma prenda en talla `M` y en talla `Oversize` se maneja como renglones independientes.
   - `addItem` e `incrementQuantity` verifican que la cantidad nunca supere `product.stock`.
2. **Detalle de Producto (`ProductDetailScreen`)**:
   - Si el producto tiene tallas, preselecciona la primera automáticamente.
   - Si `product.stock <= 0`, muestra la etiqueta **Agotado** y deshabilita el botón de compra.
3. **Compra atómica (`OrderService.createOrder`)**:
   - Usa `_firestore.batch()` (`WriteBatch`) para crear el documento en `orders` y ejecutar `FieldValue.increment(-item.quantity)` sobre cada producto en `products/{id}`.
   - Si el lote se confirma con éxito, el catálogo actualiza automáticamente el stock restante en tiempo real gracias a los `StreamBuilder`.
4. **Checkout (`CheckoutScreen`)**:
   - Precarga `address` y `phone` desde `AuthProvider.user`.
   - Al confirmar, limpia el carrito (`cart.clearCart()`), muestra un modal con los primeros 8 caracteres del ID de Firestore como folio y regresa a la pantalla principal (`popUntil((route) => route.isFirst)`).

## Comandos utilizados
```bash
# Utiliza provider, cloud_firestore, cached_network_image e intl
flutter run -d chrome
```
