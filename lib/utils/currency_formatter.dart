import 'package:intl/intl.dart';

/// Utilidad compartida (principio DRY) para dar formato consistente a precios en pesos mexicanos.
/// Reutiliza una sola instancia estática de `NumberFormat` para no recrearla en cada redibujado.
class CurrencyFormatter {
  // Instancia única en memoria configurada para pesos mexicanos sin decimales (ej. `$1,250`).
  static final NumberFormat _mxnNumberFormat = NumberFormat.currency(
    locale: 'es_MX',
    symbol: '\$',
    decimalDigits: 0,
  );

  // Constructor privado para impedir que se instancie una clase puramente estática.
  const CurrencyFormatter._();

  /// Convierte un monto numérico a cadena legible con sufijo de divisa (ej. `$1,250 MXN`).
  static String formatMxn(num amount) =>
      '${_mxnNumberFormat.format(amount)} MXN';
}
