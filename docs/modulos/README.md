# Documentación por Módulos — M-Commerce Marketplace

Índice general de la documentación técnica de **M-Commerce**, separada por módulo funcional.

## Índice de Módulos

| # | Módulo | Archivo | Resumen |
| :-: | :--- | :--- | :--- |
| 01 | Arranque y Firebase | [01_arranque_y_firebase.md](./01_arranque_y_firebase.md) | Inicialización de Flutter/Firebase, `MultiProvider` (`Auth`, `Locale`, `Cart`) y `AuthWrapper`. |
| 02 | Tema y Componentes UI | [02_tema_y_componentes_ui.md](./02_tema_y_componentes_ui.md) | Paleta Gris Platinado, `BrandAppBarTitle`, `GlassContainer`, `ProductCard` y `LogoutButton`. |
| 03 | Autenticación y Sesión | [03_autenticacion_y_sesion.md](./03_autenticacion_y_sesion.md) | Login/Registro bilingüe por correo y Google (Web/Móvil) y cierre de sesión completo. |
| 04 | Internacionalización (ES/EN) | [04_internacionalizacion.md](./04_internacionalizacion.md) | Cambio de idioma en tiempo real con `LocaleProvider` en el 100% de las pantallas. |
| 05 | Navegación y Catálogo | [05_navegacion_y_catalogo.md](./05_navegacion_y_catalogo.md) | Barra flotante cristal, 7 categorías, badge de carrito y caché optimizada (`memCacheWidth`). |
| 06 | Productos y Cloudinary | [06_productos_y_cloudinary.md](./06_productos_y_cloudinary.md) | Modelo con orden canónico de tallas (`S` a `Oversize`), subida a Cloudinary y CRUD en Firestore. |
| 07 | Perfil, Vendedor y Mis Compras | [07_perfil_y_vendedor.md](./07_perfil_y_vendedor.md) | Modo Vendedor, edición de avatar/datos, publicaciones e historial de pedidos con estatus de pago. |
| 08 | Carrito, Checkout y PayPal | [08_carrito_y_checkout.md](./08_carrito_y_checkout.md) | Carrito reactivo, compra atómica (`WriteBatch`), PayPal Sandbox y tarjetas guardadas. |
| 09 | Drops y Estudio de Diseño 3D | [09_drops_y_custom_lab_3d.md](./09_drops_y_custom_lab_3d.md) | Cuenta regresiva en vivo, mockups 3D Frente/Espalda, Serper.dev y recorte automático de fondo. |
| 10 | Pruebas, APK Release y Comandos | [10_pruebas_apk_y_comandos.md](./10_pruebas_apk_y_comandos.md) | Suite `flutter test`, íconos adaptativos, permisos Android Release y comandos del proyecto. |

## Flujo de Capas

```text
Screens / Widgets  ──►  Providers (ChangeNotifier)  ──►  Services (Firebase / Cloudinary / PayPal / Serper)  ──►  Models
```
