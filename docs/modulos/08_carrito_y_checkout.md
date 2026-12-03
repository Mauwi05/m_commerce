# Módulo 08: Detalle de Producto, Carrito, Checkout y Pasarela PayPal

## ¿Qué hace y para qué sirve?
Implementa el flujo completo de compra del Marketplace: consulta detallada con tallas ordenadas (`S` a `Oversize`), gestión reactiva del carrito validando stock disponible, pagos reales en entorno de pruebas con **PayPal Sandbox**, registro seguro de tarjetas y creación atómica de pedidos en Firestore descontando inventario.

## Archivos involucrados

| Archivo | Propósito |
| :--- | :--- |
| `lib/models/cart_item_model.dart` | Representa un renglón del carrito (`product`, `selectedSize`, `quantity`), calcula `subtotal` y serializa el ítem para la orden. |
| `lib/models/order_model.dart` | Estructura de pedido en `orders` incluyendo `paymentMethod`, `paymentStatus` (`paid`/`pending`), `transactionId` y `paymentDetails`. |
| `lib/providers/cart_provider.dart` | `ChangeNotifier` que administra los artículos indexados por `producto + talla` y evita superar el stock. |
| `lib/services/order_service.dart` | Crea órdenes y descuenta inventario en una sola transacción por lotes (`WriteBatch`), omitiendo prendas bajo demanda (`custom_`). |
| `lib/services/paypal_service.dart` | Autenticación OAuth2, creación de orden en MXN (`createOrder`) y captura de cobro (`captureOrder`) contra `api-m.sandbox.paypal.com`. |
| `web/paypal-success.html` y `web/paypal-cancel.html` | Páginas estáticas de retorno para cerrar limpiamente la pestaña de PayPal en Flutter Web. |
| `lib/screens/product_detail_screen.dart` | Vista de detalle platinada con selector de talla, stock, acceso a mensajes y carrusel horizontal de **Artículos relacionados**. |
| `lib/screens/cart_screen.dart` | Carrito con clic hacia detalle de producto, ajuste de cantidades (`-` / `+`) y acceso al checkout. |
| `lib/screens/checkout_screen.dart` | Envío autocompletado, PayPal Sandbox, tarjetas en `users/{uid}/cards` y transferencia con mensaje automático al vendedor. |
| `lib/screens/order_detail_screen.dart` | Detalle completo de compra/venta con lista de artículos, dirección, botón al chat y confirmación de pago para el vendedor. |
| `lib/screens/messages_inbox_screen.dart` y `lib/widgets/messages_action_icon.dart` | Bandeja unificada de chats (Compras y Ventas) e ícono en el Header con contador de conversaciones no leídas. |
| `lib/screens/order_chat_screen.dart` y `lib/services/chat_service.dart` | Chat bidireccional en tiempo real (`orders/{id}/messages`) con confirmación de **Enviado (`✓`)** y **Visto (`✓✓`)**. |

## Funcionamiento interno
1. **PayPal Sandbox (`PayPalService` + `CheckoutScreen`)**:
   - Genera un token OAuth2 con `paypalClientId` y `paypalSecret` desde `lib/config/api_keys.dart` (cuya plantilla pública es `api_keys.example.dart`).
   - En **Android** abre el enlace de aprobación usando `LaunchMode.inAppBrowserView` (*Chrome Custom Tab*), permitiendo aprobar el pago y volver en un toque al diálogo **"Verificar pago"**.
   - En **Web** abre una pestaña externa que al finalizar redirige a `/paypal-success.html` o `/paypal-cancel.html`.
   - Al pulsar **"Verificar pago"**, `captureOrder` confirma `COMPLETED` con PayPal y guarda el `transactionId` real con estatus `paid`.
2. **Tarjetas guardadas seguras (`users/{uid}/cards`)**:
   - Detecta automáticamente la red (`Visa`, `Mastercard`, `Amex`) y almacena únicamente metadatos no sensibles (`brand`, `last4`, `expiry`, `holderName`), nunca el número completo ni el CVV.
3. **Transferencia Bancaria + Chat Bidireccional (`ChatService` + `OrderChatScreen`)**:
   - Se eliminó el pago contra entrega para priorizar métodos trazables (`PayPal`, `Tarjeta` y `Transferencia`).
   - Al confirmar por transferencia, `OrderService.createOrder` inserta atómicamente en `orders/{id}/messages` un **mensaje automático de compra** solicitando la cuenta/CLABE al vendedor y ofrece un botón inmediato para abrir el chat.
   - El vendedor recibe el pedido en **Ventas Recibidas**, responde con sus datos bancarios y confirma el pago con `markOrderAsPaid`, actualizando `PaymentStatusBadge` a **Pagado** en vivo.
4. **Compra atómica separada por vendedor (`OrderService.createOrdersBySeller`)**:
   - Agrupa los artículos del carrito por `sellerId` dentro de un único `WriteBatch`: descuenta `FieldValue.increment(-item.quantity)` en `products` y crea una orden + sala de chat independiente por cada vendedor involucrado (enrutando los artículos `custom_` exclusivamente hacia `AdminConfig.customLabSellerId` del Administrador).
