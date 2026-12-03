import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'firebase_options.dart';
import 'providers/auth_provider.dart';
import 'providers/cart_provider.dart';
import 'providers/locale_provider.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'theme/app_theme.dart';

/// Función principal (`main`): es lo primero que ejecuta Dart al abrir la app.
/// Es `async` porque necesita esperar (`await`) a que Firebase termine de conectarse.
void main() async {
  // Inicializa el puente entre el código Dart y el sistema operativo (Android/Web)
  // antes de ejecutar cualquier plugin nativo como Firebase.
  WidgetsFlutterBinding.ensureInitialized();

  // Conecta la aplicación con tu proyecto de Firebase usando las llaves de la plataforma actual.
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Dibuja el widget raíz de toda la aplicación en pantalla.
  runApp(const MCommerceApp());
}

/// Widget raíz de la aplicación.
/// Envuelve todo en `MultiProvider` para que cualquier pantalla pueda acceder a la sesión,
/// al idioma y al carrito sin tener que pasar variables manualmente por constructores.
class MCommerceApp extends StatelessWidget {
  const MCommerceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Proveedor global de autenticación, datos del usuario actual y Modo Vendedor.
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        // Proveedor global de idioma (Español / Inglés) para traducir textos en vivo.
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
        // Proveedor global del carrito de compras, subtotales y validación de stock.
        ChangeNotifierProvider(create: (_) => CartProvider()),
      ],
      child: MaterialApp(
        // Nombre interno de la aplicación en el sistema.
        title: 'M-Commerce Marketplace',
        // Oculta la cinta roja de "DEBUG" en la esquina superior derecha.
        debugShowCheckedModeBanner: false,
        // Aplica el tema global (colores platinados, tipografías y estilos Material 3).
        theme: AppTheme.lightTheme,
        // Widget guardián que decide si mostrar el Login o la pantalla principal.
        home: const AuthWrapper(),
      ),
    );
  }
}

/// Guardián de sesión (`AuthWrapper`): escucha cambios en `AuthProvider` en tiempo real.
/// Si el usuario inicia o cierra sesión, cambia automáticamente entre `HomeScreen` y `LoginScreen`.
class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    // `watch` suscribe este widget a los cambios de `AuthProvider`.
    final authProvider = context.watch<AuthProvider>();

    // Mientras verifica si había una sesión guardada en el teléfono/navegador, muestra carga.
    if (authProvider.isInitializing) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    // Si hay usuario autenticado abre el Marketplace; si es `null`, muestra el Login.
    return authProvider.isAuthenticated
        ? const HomeScreen()
        : const LoginScreen();
  }
}
