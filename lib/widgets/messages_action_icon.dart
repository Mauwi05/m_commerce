import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/locale_provider.dart';
import '../screens/messages_inbox_screen.dart';
import '../services/chat_service.dart';
import '../theme/app_theme.dart';

/// Botón reutilizable del encabezado (`AppBar`) para entrar a la bandeja de mensajes.
/// Muestra en vivo un `Badge` con el número de conversaciones pendientes por leer
/// (incluyendo los mensajes del Custom Lab cuando inicia sesión el Administrador).
class MessagesActionIcon extends StatelessWidget {
  const MessagesActionIcon({super.key});

  @override
  Widget build(BuildContext context) {
    // Usuario autenticado actualmente (contiene `sellerIdentities` para soportar también al Admin).
    final user = context.watch<AuthProvider>().user;
    // Texto descriptivo traducido al dejar presionado el botón.
    final tooltip = context.watch<LocaleProvider>().t('messages_title');

    if (user == null || user.sellerIdentities.isEmpty) {
      return IconButton(
        tooltip: tooltip,
        icon: const Icon(Icons.chat_bubble_outline_rounded),
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const MessagesInboxScreen()),
          );
        },
      );
    }

    return StreamBuilder<int>(
      stream:
          ChatService().getUnreadConversationsCountStream(user.sellerIdentities),
      builder: (context, snapshot) {
        // Cantidad de conversaciones activas con mensajes sin leer para este usuario/vendedor/Admin.
        final unreadCount = snapshot.data ?? 0;

        return IconButton(
          tooltip: tooltip,
          icon: Badge(
            isLabelVisible: unreadCount > 0,
            label: Text('$unreadCount'),
            backgroundColor: AppColors.dropAccent,
            child: const Icon(Icons.chat_bubble_outline_rounded),
          ),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MessagesInboxScreen()),
            );
          },
        );
      },
    );
  }
}
