import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/locale_provider.dart';
import '../screens/messages_inbox_screen.dart';
import '../services/chat_service.dart';
import '../theme/app_theme.dart';

/// Botón reutilizable del encabezado (`AppBar`) para entrar a la bandeja de mensajes.
/// Muestra en vivo un `Badge` con el número de conversaciones pendientes por leer.
class MessagesActionIcon extends StatelessWidget {
  const MessagesActionIcon({super.key});

  @override
  Widget build(BuildContext context) {
    // Obtiene el UID del usuario autenticado para consultar sus mensajes no leídos.
    final uid = context.watch<AuthProvider>().user?.uid;
    // Texto descriptivo traducido al dejar presionado el botón.
    final tooltip = context.watch<LocaleProvider>().t('messages_title');

    if (uid == null || uid.isEmpty) {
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
      stream: ChatService().getUnreadConversationsCountStream(uid),
      builder: (context, snapshot) {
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
