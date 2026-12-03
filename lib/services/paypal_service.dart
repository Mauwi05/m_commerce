import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import '../config/api_keys.dart';

/// Datos iniciales al crear una orden de cobro en PayPal Sandbox.
class PayPalOrderInit {
  // ID de orden generado por PayPal (ej. `5O190127TN364715T`), necesario luego para capturar el pago.
  final String orderId;
  // Enlace web seguro donde el comprador inicia sesión en PayPal y autoriza el cargo.
  final String approveUrl;

  PayPalOrderInit({required this.orderId, required this.approveUrl});
}

/// Resultado al capturar (confirmar) una orden previamente autorizada por el comprador en PayPal.
class PayPalCaptureResult {
  // `true` únicamente cuando PayPal responde con estatus `COMPLETED`.
  final bool isCompleted;
  // ID definitivo de la transacción financiera cobrada en PayPal.
  final String? transactionId;
  // Texto de estado devuelto por la API de PayPal (`COMPLETED`, `NOT_APPROVED`, etc.).
  final String status;

  PayPalCaptureResult({
    required this.isCompleted,
    this.transactionId,
    required this.status,
  });
}

/// Servicio de integración con la API REST v2 de PayPal (entorno Sandbox).
class PayPalService {
  // URL base del servidor de pruebas (Sandbox) de PayPal REST API.
  static const String _baseUrl = 'https://api-m.sandbox.paypal.com';

  /// Obtiene un token OAuth2 temporal usando Client ID y Secret.
  Future<String> _getAccessToken() async {
    final credentials = base64Encode(
      utf8.encode('${ApiKeys.paypalClientId}:${ApiKeys.paypalSecret}'),
    );

    final response = await http.post(
      Uri.parse('$_baseUrl/v1/oauth2/token'),
      headers: {
        'Authorization': 'Basic $credentials',
        'Content-Type': 'application/x-www-form-urlencoded',
      },
      body: 'grant_type=client_credentials',
    );

    if (response.statusCode != 200) {
      throw Exception(
        'Error de autenticación con PayPal (${response.statusCode})',
      );
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return data['access_token'] as String;
  }

  /// Crea una orden de cobro en MXN y devuelve el enlace seguro de aprobación (`approveUrl`).
  Future<PayPalOrderInit> createOrder({required double amountMxn}) async {
    final token = await _getAccessToken();

    final returnUrl = kIsWeb
        ? '${Uri.base.origin}/paypal-success.html'
        : 'https://example.com';
    final cancelUrl = kIsWeb
        ? '${Uri.base.origin}/paypal-cancel.html'
        : 'https://example.com';

    final response = await http.post(
      Uri.parse('$_baseUrl/v2/checkout/orders'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'intent': 'CAPTURE',
        'purchase_units': [
          {
            'amount': {
              'currency_code': 'MXN',
              'value': amountMxn.toStringAsFixed(2),
            },
          },
        ],
        'application_context': {
          'brand_name': 'M-Commerce',
          'user_action': 'PAY_NOW',
          'return_url': returnUrl,
          'cancel_url': cancelUrl,
        },
      }),
    );

    if (response.statusCode != 201) {
      throw Exception('No se pudo crear la orden en PayPal: ${response.body}');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final links = (data['links'] as List<dynamic>?) ?? [];
    final approveLink = links.firstWhere(
      (link) => link['rel'] == 'approve',
      orElse: () => null,
    );

    if (approveLink == null) {
      throw Exception('PayPal no devolvió el enlace de pago.');
    }

    return PayPalOrderInit(
      orderId: data['id'] as String,
      approveUrl: approveLink['href'] as String,
    );
  }

  /// Verifica y captura el cobro en PayPal una vez que el usuario lo aprobó en el navegador.
  Future<PayPalCaptureResult> captureOrder(String paypalOrderId) async {
    final token = await _getAccessToken();

    final response = await http.post(
      Uri.parse('$_baseUrl/v2/checkout/orders/$paypalOrderId/capture'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
    );

    if (response.statusCode != 201 && response.statusCode != 200) {
      return PayPalCaptureResult(
        isCompleted: false,
        status: 'NOT_APPROVED',
      );
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final status = (data['status'] as String?) ?? 'UNKNOWN';

    String? captureId;
    try {
      captureId = data['purchase_units'][0]['payments']['captures'][0]['id']
          as String?;
    } catch (_) {
      captureId = paypalOrderId;
    }

    return PayPalCaptureResult(
      isCompleted: status == 'COMPLETED',
      transactionId: captureId,
      status: status,
    );
  }
}
