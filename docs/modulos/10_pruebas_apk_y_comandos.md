# Módulo 10: Pruebas, Configuración de APK Release y Comandos

## ¿Qué hace y para qué sirve?
Documenta las pruebas automatizadas del proyecto, la configuración nativa de Android para generar un instalador **APK Release** fluido y con ícono propio, y la referencia rápida de comandos.

## Archivos involucrados

| Archivo | Propósito |
| :--- | :--- |
| `test/widget_test.dart` | Suite de 9 pruebas unitarias y de widgets (`ProductModel.sortSizes`, `CartProvider`, `OrderModel`, `OrderMessageModel`, `ProductSearchHelper`, `CurrencyFormatter`, `LocaleProvider`, `BrandAppBarTitle`, `LanguageToggleButton`, `PaymentStatusBadge` y `CartActionIcon`). |
| `lib/config/api_keys.example.dart` | Plantilla segura versionada en Git para configurar `lib/config/api_keys.dart`. |
| `android/app/src/main/AndroidManifest.xml` | Define el nombre `M-Commerce`, el permiso `INTERNET` para Release y el `<queries>` `https` para `url_launcher` (Android 11+). |
| `android/app/src/main/res/mipmap-*/` | Íconos de lanzador clásicos y adaptativos (`mipmap-anydpi-v26/ic_launcher.xml` con fondo `#F5F5F5`). |
| `assets/icon/app_logo_transparent.png` | Isotipo transparente utilizado en `LoginScreen` y `BrandAppBarTitle`. |

## Comandos Clave

```bash
# Instalar paquetes
flutter pub get

# Ejecutar análisis estático y suite de pruebas
flutter analyze
flutter test

# Ejecutar en navegador Chrome
flutter run -d chrome

# Probar versión fluida de producción directo en celular conectado por USB
flutter run --release

# Generar archivo instalador APK Release (build/app/outputs/flutter-apk/app-release.apk)
flutter build apk --release

# Generar APKs aún más ligeros separados por arquitectura (arm64-v8a)
flutter build apk --release --split-per-abi
```
