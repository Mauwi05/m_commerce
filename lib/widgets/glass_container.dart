import 'dart:ui';
import 'package:flutter/material.dart';

/// Contenedor reutilizable con efecto cristal esmerilado (Glassmorphism).
/// Aplica desenfoque (`ImageFilter.blur`) sobre lo que haya detrás y un borde translúcido.
class GlassContainer extends StatelessWidget {
  // Contenido interno que irá dentro de la cápsula de cristal.
  final Widget child;
  // Radio de curvatura de las esquinas del cristal.
  final double borderRadius;
  // Intensidad del desenfoque gaussiano sobre el fondo (`sigmaX` y `sigmaY`).
  final double blur;
  // Color translúcido de tinte sobre el cristal (opcional).
  final Color? color;
  // Espaciado interno alrededor de `child`.
  final EdgeInsetsGeometry? padding;
  // Borde brillante opcional para simular el reflejo del borde del vidrio.
  final Border? border;

  const GlassContainer({
    super.key,
    required this.child,
    this.borderRadius = 24,
    this.blur = 14,
    this.color,
    this.padding,
    this.border,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: color ?? Colors.black.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(borderRadius),
            border: border ??
                Border.all(
                  color: Colors.white.withValues(alpha: 0.22),
                  width: 1,
                ),
          ),
          child: child,
        ),
      ),
    );
  }
}
