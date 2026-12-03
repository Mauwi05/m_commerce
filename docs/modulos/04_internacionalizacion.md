# Módulo 04: Internacionalización (Español / Inglés)

## ¿Qué hace y para qué sirve?
Permite alternar toda la interfaz entre español (**ES**) e inglés (**EN**) en tiempo real mediante un botón compacto en el encabezado, centralizando todos los textos en un único archivo.

## Archivos involucrados

| Archivo | Propósito |
| :--- | :--- |
| `lib/providers/locale_provider.dart` | `ChangeNotifier` con diccionarios `_es` y `_en` (194 llaves con paridad 100%), propiedad `languageCode`, `toggleLanguage()` y método `t(key)`. |
| `lib/widgets/language_toggle_button.dart` | Botón reutilizable que muestra el código activo (`ES`/`EN`) y dispara `toggleLanguage()`. |
| `lib/main.dart` | Registra `LocaleProvider` dentro de `MultiProvider`. |
| `lib/screens/login_screen.dart` | Traduce inicio de sesión, registro y el diálogo completo de recuperación de contraseña. |
| `lib/screens/explore_screen.dart` | Traduce buscador, artículos relacionados, 7 categorías, Hero Banner y estados vacíos. |
| `lib/screens/home_screen.dart` | Traduce pestañas y etiquetas de la barra flotante. |
| `lib/screens/profile_screen.dart` | Traduce perfil, panel de vendedor y textos de publicaciones. |
| `lib/screens/edit_profile_screen.dart` | Traduce campos y mensajes del formulario de edición de perfil. |
| `lib/screens/add_product_screen.dart` | Traduce todo el formulario de publicación de productos, validaciones y switches de Drop/Custom Lab. |
| `lib/screens/product_detail_screen.dart` | Traduce stock, selección de talla, descripción y botón de agregar al carrito. |
| `lib/screens/cart_screen.dart` | Traduce estados vacíos, etiquetas de talla, subtotales y botón de ir al pago. |
| `lib/screens/checkout_screen.dart` | Traduce datos de envío, PayPal, tarjetas, transferencia con aviso automático y confirmación. |
| `lib/screens/order_detail_screen.dart`, `order_chat_screen.dart` y `messages_inbox_screen.dart` | Traducen detalle de compra/venta, bandeja de mensajes, confirmaciones (`Enviado` / `Visto`) y notificaciones. |
| `lib/widgets/product_card.dart` y `payment_status_badge.dart` | Traducen la insignia `EXCLUSIVO` / `LIMITED` y el estado `Pagado` / `Paid`. |
| `lib/widgets/logout_button.dart` | Traduce tooltip, título, mensaje y acciones del modal de cierre de sesión. |

## Funcionamiento interno
1. Las pantallas leen textos con `final loc = context.watch<LocaleProvider>();` y `loc.t('llave')`.
2. Al presionar el botón de idioma, `context.read<LocaleProvider>().toggleLanguage()` invierte `_isEnglish` y llama a `notifyListeners()`, redibujando automáticamente las vistas suscritas.

## Comandos utilizados
```bash
# Utiliza Provider (ya instalado en el Módulo 01)
flutter pub add provider
```
