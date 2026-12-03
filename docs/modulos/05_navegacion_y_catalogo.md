# Módulo 05: Navegación Principal y Catálogo en Tiempo Real

## ¿Qué hace y para qué sirve?
Provee el cascarón principal de la app con barra de navegación flotante estilo cristal y la pantalla de exploración donde los compradores ven los productos publicados en tiempo real y los filtran por categoría.

## Archivos involucrados

| Archivo | Propósito |
| :--- | :--- |
| `lib/screens/home_screen.dart` | Contenedor con `IndexedStack` (4 pestañas), barra flotante `Floating Glass Pill` y listener de notificaciones de mensajes en vivo. |
| `lib/screens/explore_screen.dart` | Catálogo principal con buscador en vivo, artículos relacionados, Hero Banner editorial, 7 categorías y cuadrícula 2 columnas. |
| `lib/utils/product_search_helper.dart` | Motor de búsqueda sin acentos y sugerencia de artículos relacionados por categoría/marca. |

## Funcionamiento interno
- **`HomeScreen`**:
  - Mantiene 4 pestañas vivas con `IndexedStack`: Explorar (`ExploreScreen`), Exclusivos (`DropsScreen`), Estudio 3D (`CustomLabScreen`) y Perfil (`ProfileScreen`).
  - Escucha en tiempo real `ChatService.getUserConversationsStream(uid)` para mostrar notificaciones flotantes (`SnackBar`) con acceso directo cuando llega un mensaje nuevo.
- **`ExploreScreen` + `ProductSearchHelper`**:
  - `AppBar` con selector `ES`/`EN`, botón de mensajes con badge en vivo (`MessagesActionIcon`), carrito (`CartActionIcon`) y `LogoutButton`.
  - Integra un buscador tolerante a tildes (`lib/utils/product_search_helper.dart`) que muestra coincidencias directas y una sección automática de **Artículos relacionados con tu búsqueda** según afinidad de categoría o tienda.
  - Se suscribe a `ProductService.getProductsStream()` mediante `StreamBuilder<List<ProductModel>>`.
  - Filtra las 7 categorías (`todo`, `ropa`, `tecnologia`, `videojuegos`, `juguetes`, `joyeria`, `accesorios`) en memoria para evitar errores de índices compuestos en Firestore.
  - Muestra un Hero Banner con botón directo a la pestaña de Drops (`onGoToDrops`) y una cuadrícula `SliverGrid` con `ProductCard` que al tocarse navega a `ProductDetailScreen`.

## Comandos utilizados
```bash
# Probar navegación y feed en tiempo real en navegador
flutter run -d chrome
```
