# M-Commerce Marketplace

Aplicación móvil y web de comercio electrónico multi-vendedor desarrollada con **Flutter**, **Firebase**, **Cloudinary**, **Serper.dev** y **PayPal REST API (Sandbox)**.

Combina un catálogo multi-categoría en tiempo real (Moda, Tecnología, Videojuegos, Juguetes, Joyería y Accesorios) con lanzamientos de edición limitada (**Drops** con cuenta regresiva en vivo), un **Estudio de Diseño 3D** con manipulación táctil directa y un sistema de **Chat en Tiempo Real Comprador ↔ Vendedor** integrado a los pedidos.

---

## Características Principales

- **Autenticación Multiplataforma (Web + Android):** Registro, inicio de sesión bilingüe con Correo/Contraseña y Google Sign-In (`v7.x`), **recuperación de contraseña por correo** (`sendPasswordResetEmail`) y cierre de sesión completo con limpieza de caché.
- **Marketplace Multi-Vendedor y Buscador de Artículos Relacionados:** Cualquier usuario puede activar su **Modo Vendedor** desde su perfil, subir productos a **Cloudinary** y administrar sus **Ventas Recibidas**. Incluye un **buscador en vivo tolerante a acentos** en Explorar que sugiere artículos relacionados por categoría/marca y un carrusel de **Artículos relacionados** dentro del detalle de cada producto.
- **Drops Exclusivos:** Pestaña dedicada a lanzamientos limitados (72 h) con temporizador regresivo en vivo (`DDd : HHh : MMm : SSs`) e indicador de stock restante.
- **Estudio de Diseño 3D (Custom Lab):**
  - Mockup 3D realista de frente y espalda con 7 colores modulados que conservan pliegues y costuras reales.
  - Recuadro de edición interactivo con **4 nodos circulares en las esquinas** y soporte *pinch-to-zoom* (sin imprimirse en la imagen exportada).
  - Buscador visual de ilustraciones vía **Serper.dev** (con paginación *"Otras opciones"* y filtro anti-mockups) o carga desde galería.
  - Algoritmo propio en `dart:ui` (*Border Flood-Fill*) para **quitar fondos automáticamente** y aplicar **acabado Vector / Serigrafía**.
- **Carrito, Checkout, PayPal y Chat Comprador ↔ Vendedor:**
  - Clic directo desde el carrito para inspeccionar el detalle del producto, control reactivo de inventario por talla (`S` a `Oversize`) y actualización atómica con `WriteBatch`.
  - Métodos de pago: **PayPal Sandbox** (OAuth2 + captura real en MXN, pestaña integrada en Android y páginas de retorno en Web), **Tarjetas guardadas** seguras (`marca`, `últimos 4 dígitos`, `vigencia`) y **Transferencia bancaria**.
  - Al elegir **Transferencia bancaria**, se envía automáticamente un mensaje al chat del pedido (`orders/{id}/messages`) solicitando la CLABE al vendedor, quien puede responder en vivo y confirmar el pago recibido.
  - **Bandeja de Mensajes por Vendedor, Perfil Admin, Confirmaciones (`✓` / `✓✓`) y Notificaciones In-App:** Al comprar artículos de distintos vendedores, el checkout genera órdenes y salas de chat independientes ligadas exclusivamente al vendedor dueño de cada producto (y enruta los diseños del **Custom Lab** únicamente al perfil Administrador `admin@mcommerce.com`). Incluye botón en el Header (`MessagesActionIcon`), bandeja unificada con foto del producto (`MessagesInboxScreen`), **Enviado (`✓`)** / **Visto (`✓✓`)** y alertas flotantes en tiempo real.
- **100% Bilingüe (ES / EN) y Clean Code:** Cambio instantáneo entre Español e Inglés en todas las pantallas, componentes DRY reutilizables (`BrandAppBarTitle`, `CartActionIcon`, `PaymentStatusBadge`, `LogoutButton`, `GlassContainer`) y caché de memoria (`memCacheWidth`) para scroll a 60/120 FPS.

---

## Arquitectura del Proyecto

```text
lib/
├── main.dart                         # Inicialización de Firebase, MultiProvider y AuthWrapper
├── firebase_options.dart             # Credenciales Firebase por plataforma
├── config/
│   ├── admin_config.dart             # Perfil Administrador oficial receptor del Custom Lab
│   ├── api_keys.example.dart         # Plantilla pública de claves API
│   └── api_keys.dart                 # Claves privadas locales (ignorado en Git)
├── theme/
│   └── app_theme.dart                # Paleta Gris Platinado, tipografía y ThemeData Material 3
├── models/
│   ├── user_model.dart               # Usuario (comprador / vendedor)
│   ├── product_model.dart            # Producto y ordenamiento canónico de tallas
│   ├── cart_item_model.dart          # Renglón del carrito (producto + talla + cantidad)
│   └── order_model.dart              # Pedido, vendedores involucrados, folio corto y estado de pago
├── services/
│   ├── auth_service.dart             # Firebase Auth, Google Sign-In y colección users
│   ├── product_service.dart          # Streams en tiempo real y CRUD sobre products
│   ├── order_service.dart            # Creación atómica de órdenes, ventas recibidas y confirmación de pago
│   ├── chat_service.dart             # Mensajería en tiempo real Comprador <-> Vendedor por pedido
│   ├── cloudinary_service.dart       # Subida de fotos y diseños 3D a Cloudinary
│   ├── serper_service.dart           # Búsqueda visual de ilustraciones y paginación
│   ├── image_cutout_service.dart     # Recorte automático de fondo (Flood-Fill) y filtro vector
│   └── paypal_service.dart           # OAuth2, creación y captura de cobros en PayPal Sandbox
├── providers/
│   ├── auth_provider.dart            # Estado global de sesión, perfil y restablecimiento de contraseña
│   ├── locale_provider.dart          # Diccionarios reactivos Español / Inglés (100% cobertura)
│   └── cart_provider.dart            # Estado del carrito y límites de stock
├── utils/
│   ├── currency_formatter.dart       # Formateador compartido en pesos mexicanos ($MXN)
│   └── product_search_helper.dart    # Buscador normalizado y motor de artículos relacionados
├── screens/
│   ├── login_screen.dart             # Login ("Bienvenido"), registro y recuperación de contraseña
│   ├── home_screen.dart              # Contenedor principal con barra cristal y notificaciones de chat
│   ├── explore_screen.dart           # Catálogo general, buscador y artículos relacionados
│   ├── drops_screen.dart             # Lanzamientos exclusivos con cuenta regresiva
│   ├── custom_lab_screen.dart        # Estudio de Diseño 3D con nodos de esquina y pellizco
│   ├── product_detail_screen.dart    # Detalle de producto, tallas y carrusel de relacionados
│   ├── cart_screen.dart              # Carrito con navegación a detalle de artículo
│   ├── checkout_screen.dart          # PayPal Sandbox, tarjetas y transferencia con aviso automático
│   ├── order_detail_screen.dart      # Detalle de compra/venta y confirmación de pago recibido
│   ├── order_chat_screen.dart        # Chat en vivo con confirmación de envío (✓) y visto (✓✓)
│   ├── messages_inbox_screen.dart    # Bandeja unificada de conversaciones (Compras y Ventas)
│   ├── profile_screen.dart           # Perfil, Mis Publicaciones, Ventas Recibidas y Mis Compras
│   ├── edit_profile_screen.dart      # Edición de avatar y datos de usuario
│   └── add_product_screen.dart       # Formulario bilingüe de publicación de productos
└── widgets/
    ├── brand_app_bar_title.dart      # Encabezado reutilizable con isotipo transparente
    ├── language_toggle_button.dart   # Selector compacto reutilizable ES / EN
    ├── cart_action_icon.dart         # Ícono de carrito con Badge reactivo aislado
    ├── messages_action_icon.dart     # Ícono de mensajes con contador de no leídos en vivo
    ├── glass_container.dart          # Contenedor con desenfoque (Glassmorphism)
    ├── logout_button.dart            # Botón de salida con modal de confirmación
    ├── payment_status_badge.dart     # Insignia reutilizable Pagado / Pago pendiente
    └── product_card.dart             # Tarjeta platinada de producto
```

---

## Instalación y Configuración Local

1. **Instalar dependencias:**
   ```bash
   flutter pub get
   ```

2. **Configurar claves privadas (`api_keys.dart`):**
   Copia la plantilla `lib/config/api_keys.example.dart` a `lib/config/api_keys.dart` y coloca tus credenciales de **Serper.dev** y **PayPal Sandbox**:
   ```bash
   cp lib/config/api_keys.example.dart lib/config/api_keys.dart
   ```

3. **Ejecutar en desarrollo (Web o Android):**
   ```bash
   # Navegador Chrome
   flutter run -d chrome

   # Dispositivo Android en modo fluido (Release)
   flutter run --release
   ```

4. **Generar instalador APK de producción:**
   ```bash
   flutter build apk --release
   ```
   El archivo `.apk` se genera en `build/app/outputs/flutter-apk/app-release.apk`.

5. **Ejecutar pruebas y análisis estático:**
   ```bash
   flutter analyze
   flutter test
   ```

---

## Documentación Técnica por Módulo

Consulta el desglose detallado de cada módulo en [`docs/modulos/README.md`](./docs/modulos/README.md).
