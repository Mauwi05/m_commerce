import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/locale_provider.dart';

/// Insignia reutilizable que muestra si un pedido está `Pagado` (verde) o con `Pago pendiente` (naranja).
class PaymentStatusBadge extends StatelessWidget {
  // `true` = muestra etiqueta verde 'Pagado'; `false` = muestra etiqueta naranja 'Pago pendiente'.
  final bool isPaid;
  // Tamaño de letra configurable según se use en lista compacta o en pantalla de detalle.
  final double fontSize;

  const PaymentStatusBadge({
    super.key,
    required this.isPaid,
    this.fontSize = 11,
  });

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocaleProvider>();
    final color = isPaid ? Colors.green : Colors.orange;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        isPaid ? loc.t('status_paid') : loc.t('status_pending'),
        style: TextStyle(
          color: isPaid ? Colors.green : Colors.orange[800],
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
