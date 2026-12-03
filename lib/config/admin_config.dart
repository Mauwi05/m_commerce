/// Configuración central de la cuenta Administradora oficial de M-Commerce.
/// Todos los pedidos y mensajes generados en el Estudio de Diseño 3D (Custom Lab)
/// se enrutan exclusivamente hacia este perfil de Administrador.
class AdminConfig {
  // Constructor privado para evitar instanciar una clase de constantes estáticas.
  const AdminConfig._();

  // Correo oficial de inicio de sesión del Administrador.
  static const String adminEmail = 'admin@mcommerce.com';

  // Contraseña inicial de auto-aprovisionamiento en el primer inicio de sesión.
  static const String adminBootstrapPassword = 'AdminMCommerce2026';

  // Nombre público mostrado en el perfil del Administrador.
  static const String adminDisplayName = 'Admin M-Commerce';

  // Identificador exclusivo asignado como `sellerId` a todas las prendas del Custom Lab.
  static const String customLabSellerId = 'mcommerce_admin_lab';

  // Nombre comercial oficial del Estudio de Diseño 3D mostrado a los compradores.
  static const String customLabStoreName = 'M-Commerce Lab';

  /// Comprueba sin distinguir mayúsculas/minúsculas si un correo corresponde al Administrador.
  static bool isAdminEmail(String email) =>
      email.trim().toLowerCase() == adminEmail;
}
