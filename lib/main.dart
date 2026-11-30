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

/// Punto de entrada principal de la aplicación.
void main() async {
  // Garantiza que los bindings nativos de Flutter estén listos antes de usar código asíncrono.
  WidgetsFlutterBinding.ensureInitialized();

  // Inicializa Firebase usando las credenciales correspondientes a la plataforma actual (Web/Android/iOS).
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const MCommerceApp());
}

/// Widget raíz que inyecta los estados globales (Providers) y configura MaterialApp.
class MCommerceApp extends StatelessWidget {
  const MCommerceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Maneja sesión de usuario, perfil y modo vendedor.
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        // Maneja traducciones en tiempo real (Español / Inglés).
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
        // Maneja los artículos agregados al carrito y validación de stock.
        ChangeNotifierProvider(create: (_) => CartProvider()),
      ],
      child: MaterialApp(
        title: 'M-Commerce Marketplace',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: const AuthWrapper(),
      ),
    );
  }
}

/// Decide qué pantalla mostrar según el estado de autenticación del usuario.
class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();

    // Mientras comprueba si había una sesión guardada al abrir la app, muestra un indicador de carga.
    if (authProvider.isInitializing) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    // Si hay sesión activa lleva al catálogo principal; si no, muestra el Login.
    return authProvider.isAuthenticated
        ? const HomeScreen()
        : const LoginScreen();
  }
}
