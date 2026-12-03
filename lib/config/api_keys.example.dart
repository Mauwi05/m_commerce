/// Plantilla pública de configuración de claves privadas.
///
/// Para ejecutar el proyecto localmente:
/// 1. Copia este archivo con el nombre `lib/config/api_keys.dart`.
/// 2. Coloca tus credenciales reales en cada constante.
class ApiKeys {
  // Llave de Serper.dev usada en `SerperService` para buscar ilustraciones en el Estudio 3D.
  static const String serperApiKey = 'TU_SERPER_API_KEY';

  // Client ID de tu aplicación REST en PayPal Developer (modo Sandbox / pruebas).
  static const String paypalClientId = 'TU_PAYPAL_SANDBOX_CLIENT_ID';

  // Secret Key de tu aplicación REST en PayPal Developer para generar tokens OAuth2.
  static const String paypalSecret = 'TU_PAYPAL_SANDBOX_SECRET';
}
