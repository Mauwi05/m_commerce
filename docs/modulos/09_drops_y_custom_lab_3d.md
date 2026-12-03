# Módulo 09: Drops Exclusivos y Estudio de Diseño 3D (Custom Lab)

## ¿Qué hace y para qué sirve?
Reúne las dos experiencias diferenciales del Marketplace:
1. **Drops Exclusivos:** lanzamientos de edición limitada con cuenta regresiva en vivo segundo a segundo.
2. **Estudio de Diseño 3D:** personalizador interactivo de prendas con mockups 3D de frente y espalda, buscador visual de ilustraciones y recorte automático de fondos en tiempo real.

## Archivos involucrados

| Archivo | Propósito |
| :--- | :--- |
| `lib/screens/drops_screen.dart` | Feed en tiempo real de productos con `isDrop == true` y temporizador `DDd : HHh : MMm : SSs` mediante `Timer.periodic`. |
| `lib/screens/custom_lab_screen.dart` | Lienzo interactivo con mockup 3D Frente/Espalda, 7 colores realistas, buscador de diseños, switches de recorte/vector y envío al carrito. |
| `lib/services/serper_service.dart` | Cliente HTTP hacia `google.serper.dev/images` con paginación (*"Otras opciones"*), rotación de estilos y filtro que descarta fotos de camisas/mockups. |
| `lib/services/image_cutout_service.dart` | Procesamiento de píxeles en `dart:ui`: recorte de fondo exterior por inundación de bordes (*Flood-Fill*) con *anti-aliasing* y filtro de serigrafía/vector. |
| `assets/mockups/` | 4 mockups 3D de estudio transparentes (`tshirt_white_front/back.png` y `tshirt_dark_front/back.png`). |

## Funcionamiento interno
- **Mockup 3D multi-color:** Usa los renders 3D nativos para negro y blanco, y aplica `ColorFilter.mode(color, BlendMode.modulate)` sobre el mockup blanco para los demás colores, conservando el 100% de las sombras, costuras y pliegues de la tela.
- **Recorte inteligente de fondo (`ImageCutoutService`):**
  - Muestrea los 4 bordes de la imagen para detectar fondos sólidos o cuadrículas gris/blanco de falsos PNG.
  - Ejecuta *BFS Flood-Fill* desde las orillas hacia adentro según la sensibilidad elegida, volviendo transparente el exterior **sin borrar detalles blancos internos** del dibujo.
  - El modo **Vector / Serigrafía** realza contraste/saturación y cuantiza tonos suavemente para simular tinta estampada.
- **Manipulación táctil directa con esquinas y pellizco:**
  - El diseño estampado cuenta con un **marco de edición interactivo con 4 nodos circulares (`●`) en las esquinas** que permite moverlo arrastrando el centro, estirarlo con un solo dedo desde cualquier esquina o escalar con dos dedos (*pinch-to-zoom*).
  - Esta capa de edición vive separada de `RepaintBoundary`, garantizando que el recuadro y los círculos guía **nunca aparezcan impresos** en la imagen PNG final enviada a Cloudinary y al carrito.
- **Captura hacia el carrito:** `RepaintBoundary` exporta el mockup 3D con el diseño ya posicionado a PNG, lo sube a Cloudinary (`m_commerce/custom_lab`) y lo agrega a `CartProvider`.
