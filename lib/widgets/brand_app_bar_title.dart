import 'package:flutter/material.dart';

/// Encabezado reutilizable del AppBar que muestra el isotipo transparente junto al título de la sección.
/// Aplica el principio DRY evitando duplicar la estructura de marca en cada pestaña principal.
class BrandAppBarTitle extends StatelessWidget {
  final String title;
  final double logoSize;

  const BrandAppBarTitle({
    super.key,
    required this.title,
    this.logoSize = 28,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/icon/app_logo_transparent.png',
          width: logoSize,
          height: logoSize,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            title,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
