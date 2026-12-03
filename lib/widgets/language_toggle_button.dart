import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/locale_provider.dart';
import '../theme/app_theme.dart';

/// Botón en píldora reutilizable (`ES` / `EN`) para alternar el idioma activo en el `AppBar`.
/// Aísla la escucha de `LocaleProvider` y evita duplicar estilos entre `LoginScreen` y `ExploreScreen`.
class LanguageToggleButton extends StatelessWidget {
  // Si es `true`, reduce ligeramente el padding e ícono para caber junto a más acciones en el Header.
  final bool compact;

  const LanguageToggleButton({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    // Código corto actual ('ES' o 'EN') leído reactivamente del proveedor de idioma.
    final code = context.watch<LocaleProvider>().languageCode;

    return TextButton.icon(
      onPressed: () => context.read<LocaleProvider>().toggleLanguage(),
      icon: Icon(
        Icons.language,
        size: compact ? 16 : 18,
        color: AppColors.textPrimary,
      ),
      label: Text(
        code,
        style: TextStyle(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w700,
          fontSize: compact ? 12 : 13,
        ),
      ),
      style: TextButton.styleFrom(
        backgroundColor: AppColors.surface,
        minimumSize: Size.zero,
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 12,
          vertical: 6,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
    );
  }
}
