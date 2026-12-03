import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/locale_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_container.dart';
import 'custom_lab_screen.dart';
import 'drops_screen.dart';
import 'explore_screen.dart';
import 'profile_screen.dart';

/// Contenedor principal con navegación por pestañas y barra inferior flotante tipo cristal.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Índice de la pestaña activa actualmente (0: Explorar, 1: Drops, 2: Estudio 3D, 3: Perfil).
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocaleProvider>();

    // Lista ordenada de las 4 pantallas principales que viven dentro de `IndexedStack`.
    final screens = [
      ExploreScreen(
        onGoToDrops: () => setState(() => _currentIndex = 1),
      ),
      const DropsScreen(),
      const CustomLabScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      extendBody: true,
      // IndexedStack conserva el scroll y estado de las 4 pestañas al cambiar entre ellas.
      body: Stack(
        children: [
          IndexedStack(
            index: _currentIndex,
            children: screens,
          ),

          // Barra de navegación flotante estilo cristal (Floating Glass Pill)
          Positioned(
            left: 24,
            right: 24,
            bottom: 20,
            child: SafeArea(
              child: GlassContainer(
                borderRadius: 32,
                blur: 18,
                color: AppColors.primary.withValues(alpha: 0.82),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _navItem(Icons.grid_view_rounded, loc.t('nav_explore'), 0),
                    _navItem(Icons.bolt_rounded, loc.t('nav_drops'), 1),
                    _navItem(Icons.auto_awesome_rounded, loc.t('nav_lab'), 2),
                    _navItem(Icons.person_outline_rounded, loc.t('nav_profile'), 3),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Construye cada botón de la barra flotante expandiendo su texto cuando está activo.
  Widget _navItem(IconData icon, String label, int index) {
    final isSelected = _currentIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _currentIndex = index),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? Colors.white.withValues(alpha: 0.18)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 22,
              color: isSelected
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.55),
            ),
            if (isSelected) ...[
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
