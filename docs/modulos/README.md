# Documentación por Módulos — M-Commerce Marketplace

Índice general de la documentación técnica de **M-Commerce**, separada por módulo funcional.

## Índice de Módulos

| # | Módulo | Archivo | Resumen |
| :-: | :--- | :--- | :--- |
| 01 | Arranque y Firebase | [01_arranque_y_firebase.md](./01_arranque_y_firebase.md) | Inicialización de Flutter/Firebase, `MultiProvider` (`Auth`, `Locale`, `Cart`) y `AuthWrapper`. |
| 02 | Tema y Componentes UI | [02_tema_y_componentes_ui.md](./02_tema_y_componentes_ui.md) | Paleta Gris Platinado, `BrandAppBarTitle`, `LanguageToggleButton`, `MessagesActionIcon`, `CartActionIcon` y `CurrencyFormatter`. |
| 03 | Autenticación y Sesión | [03_autenticacion_y_sesion.md](./03_autenticacion_y_sesion.md) | Login/Registro bilingüe, Google Sign-In, recuperación de contraseña por correo y cierre de sesión limpio. |
| 04 | Internacionalización (ES/EN) | [04_internacionalizacion.md](./04_internacionalizacion.md) | Cambio de idioma en tiempo real con `LocaleProvider` (194 llaves ES/EN con paridad total). |
| 05 | Navegación y Catálogo | [05_navegacion_y_catalogo.md](./05_navegacion_y_catalogo.md) | Barra flotante cristal, notificaciones in-app, 7 categorías, buscador y caché `memCacheWidth`. |
| 06 | Productos y Cloudinary | [06_productos_y_cloudinary.md](./06_productos_y_cloudinary.md) | Modelo con orden canónico de tallas (`XS` a `Oversize`), subida a Cloudinary y CRUD en Firestore. |
| 07 | Perfil, Vendedor y Mis Compras | [07_perfil_y_vendedor.md](./07_perfil_y_vendedor.md) | Modo Vendedor, edición de avatar/datos, publicaciones, Ventas Recibidas y Mis Compras. |
| 08 | Carrito, Checkout y PayPal | [08_carrito_y_checkout.md](./08_carrito_y_checkout.md) | Carrito reactivo, compra atómica (`WriteBatch`), PayPal Sandbox, tarjetas y transferencia bancaria. |
| 09 | Drops y Estudio de Diseño 3D | [09_drops_y_custom_lab_3d.md](./09_drops_y_custom_lab_3d.md) | Cuenta regresiva en vivo, mockups 3D Frente/Espalda, Serper.dev y recorte automático de fondo. |
| 10 | Pruebas, APK Release y Comandos | [10_pruebas_apk_y_comandos.md](./10_pruebas_apk_y_comandos.md) | Suite `flutter test`, íconos adaptativos, permisos Android Release y comandos del proyecto. |
| 11 | Mensajería, Visto (`✓✓`) y Buscador | [11_mensajeria_notificaciones_y_buscador.md](./11_mensajeria_notificaciones_y_buscador.md) | Bandeja de chats, confirmación de envío/lectura, alertas en vivo y motor de artículos relacionados. |

## Flujo de Capas

```text
Screens / Widgets  ──►  Providers / Utils  ──►  Services (Firebase / Cloudinary / PayPal / Serper)  ──►  Models
```
