# Módulo 11: Bandeja de Mensajes, Confirmaciones (`✓` / `✓✓`), Notificaciones y Buscador

## ¿Qué hace y para qué sirve?
Agrupa las funciones avanzadas de comunicación en tiempo real y descubrimiento de catálogo del Marketplace:
1. **Bandeja Unificada de Mensajes (`MessagesInboxScreen` + `MessagesActionIcon`):** acceso desde el encabezado de la app a todas las conversaciones activas (tanto de Compras realizadas como de Ventas recibidas) con contador en vivo de chats sin leer.
2. **Confirmación de Envío (`✓`) y Visto (`✓✓`):** indicadores de entrega y lectura en tiempo real dentro de cada burbuja de `OrderChatScreen`.
3. **Notificaciones In-App en Tiempo Real:** avisos flotantes automáticos en `HomeScreen` cuando llega un mensaje nuevo de un comprador o vendedor.
4. **Buscador Inteligente y Artículos Relacionados (`ProductSearchHelper`):** motor tolerante a tildes y mayúsculas que sugiere productos afines tanto al buscar en `ExploreScreen` como al consultar `ProductDetailScreen`.

## Archivos involucrados

| Archivo | Propósito |
| :--- | :--- |
| `lib/services/chat_service.dart` | Gestiona el envío atómico (`WriteBatch`), marcado de lectura (`markMessagesAsRead`), bandeja unificada (`getUserConversationsStream`) y conteo de no leídos (`getUnreadConversationsCountStream`). |
| `lib/models/order_model.dart` | Almacena el resumen de actividad del chat (`lastMessage`, `lastSenderId`, `lastSenderName`, `lastMessageAt` y `unreadBy`) y resuelve destinatarios (`recipientIdsFor`) y contraparte (`counterpartyName`). |
| `lib/screens/order_chat_screen.dart` | Sala de chat en tiempo real que sincroniza automáticamente la lectura al abrir/recibir mensajes y muestra `✓ Enviado` o `✓✓ Visto`. |
| `lib/screens/messages_inbox_screen.dart` | Lista de conversaciones ordenada por el mensaje más reciente, con insignia de rol (`Compra` / `Venta`), folio corto, estado de pago y punto indicador de no leído. |
| `lib/widgets/messages_action_icon.dart` | Botón reutilizable para `AppBar` con `Badge` reactivo conectado al stream de conversaciones pendientes. |
| `lib/screens/home_screen.dart` | Escucha llegadas nuevas en segundo plano dentro de la sesión activa y despliega un `SnackBar` flotante con botón directo **«Ver»**. |
| `lib/utils/product_search_helper.dart` | Normalizador de texto sin acentos, diccionario semántico por categoría y generador de coincidencias directas + artículos relacionados. |

## Funcionamiento interno
1. **Aislamiento por Vendedor y Enrutamiento Exclusivo del Custom Lab al Admin:**
   - Cada producto del catálogo pertenece al `sellerId` del vendedor que lo publicó, mientras que las prendas creadas en `CustomLabScreen` asignan `AdminConfig.customLabSellerId` (`mcommerce_admin_lab`).
   - En `OrderService.createOrdersBySeller`, si un carrito combina artículos de distintos vendedores, se genera una orden y conversación 1 a 1 independiente por cada `sellerId`. Así ningún vendedor ve mensajes ni cuentas bancarias de otro vendedor, y todos los pedidos/chats del Custom Lab llegan **únicamente** al perfil Administrador (`admin@mcommerce.com`).
2. **Confirmaciones de envío y lectura sin índices compuestos:**
   - Al enviar un mensaje, `ChatService.sendMessage` guarda la burbuja con `isRead: false` (`✓ Enviado`) e inserta el UID del destinatario en `orders/{orderId}.unreadBy` mediante `FieldValue.arrayUnion`.
   - Cuando el destinatario abre `OrderChatScreen` (o ya está dentro cuando llega el mensaje), `_syncReadReceipts` invoca `markMessagesAsRead`, retirando su UID de `unreadBy` y actualizando `isRead: true` (`✓✓ Visto` en azul cielo `#38BDF8`).
2. **Notificaciones In-App sin alertas falsas al arrancar:**
   - `HomeScreen` memoriza en su primera lectura las marcas `lastMessageAt` existentes (`_initialLoadDone`) y solo dispara el banner flotante cuando detecta un `lastMessageAt` estrictamente posterior enviado por otra persona (`lastSenderId != uid`).
3. **Motor de búsqueda y Artículos Relacionados (`ProductSearchHelper`):**
   - `normalize(input)` convierte a minúsculas y elimina tildes (`á→a`, `é→e`, `í→i`, `ó→o`, `ú→u`, `ñ→n`).
   - `searchWithRelated` devuelve `directMatches` (coincidencia en título, descripción, tienda o categoría) y `relatedMatches` (otros productos de la misma categoría detectada o vocabulario semántico afín, sin duplicar resultados).
   - `getRelatedForProduct` alimenta el carrusel horizontal de `ProductDetailScreen` priorizando artículos de la misma categoría y tienda, excluyendo el producto actual.
