import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/order_model.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../providers/locale_provider.dart';
import '../services/chat_service.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_container.dart';
import 'custom_lab_screen.dart';
import 'drops_screen.dart';
import 'explore_screen.dart';
import 'order_chat_screen.dart';
import 'profile_screen.dart';

/// Contenedor principal con navegación por pestañas, barra inferior flotante tipo cristal
/// y escucha activa de notificaciones de mensajes entrantes en tiempo real.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Servicio de mensajería para detectar en vivo cuando llega un mensaje nuevo al usuario.
  final _chatService = ChatService();
  // Índice de la pestaña activa actualmente (0: Explorar, 1: Drops, 2: Estudio 3D, 3: Perfil).
  int _currentIndex = 0;

  // Suscripción en tiempo real a las conversaciones del usuario autenticado.
  StreamSubscription<List<OrderModel>>? _conversationsSub;
  // UID del usuario al que pertenece la suscripción actual (permite reiniciar si cambia de cuenta).
  String? _listeningUid;
  // Indica si ya se procesó la carga inicial para no notificar mensajes antiguos al abrir la app.
  bool _initialLoadDone = false;
  // Registro de la última marca de tiempo conocida por cada pedido (`orderId -> lastMessageAt`).
  final Map<String, DateTime> _knownMessageTimes = {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final user = context.watch<AuthProvider>().user;
    if (user?.uid != _listeningUid) {
      _bindNotificationListener(user);
    }
  }

  @override
  void dispose() {
    _conversationsSub?.cancel();
    super.dispose();
  }

  /// Conecta el listener en tiempo real para mostrar un aviso flotante cuando entra un mensaje nuevo.
  void _bindNotificationListener(UserModel? user) {
    _conversationsSub?.cancel();
    _listeningUid = user?.uid;
    _initialLoadDone = false;
    _knownMessageTimes.clear();

    if (user == null || user.uid.isEmpty) return;
    final myIdentities = user.sellerIdentities;

    _conversationsSub = _chatService
        .getUserConversationsStream(
          uid: user.uid,
          sellerIdentities: myIdentities,
        )
        .listen((orders) {
      if (!mounted) return;

      // En la primera lectura solo memoriza el estado actual sin disparar alertas viejas.
      if (!_initialLoadDone) {
        for (final order in orders) {
          if (order.lastMessageAt != null) {
            _knownMessageTimes[order.id] = order.lastMessageAt!;
          }
        }
        _initialLoadDone = true;
        return;
      }

      for (final order in orders) {
        final msgTime = order.lastMessageAt;
        if (msgTime == null) continue;

        final previousTime = _knownMessageTimes[order.id];
        _knownMessageTimes[order.id] = msgTime;

        final isNewArrival =
            previousTime == null || msgTime.isAfter(previousTime);
        final isIncomingFromOther = order.lastSenderId != null &&
            !myIdentities.contains(order.lastSenderId);

        if (isNewArrival &&
            isIncomingFromOther &&
            order.hasUnreadForIds(myIdentities)) {
          _showIncomingMessageBanner(order);
        }
      }
    });
  }

  /// Muestra una notificación in-app flotante con acceso directo a la conversación del pedido.
  void _showIncomingMessageBanner(OrderModel order) {
    if (!mounted) return;
    final loc = context.read<LocaleProvider>();
    final sender = order.lastSenderName ?? loc.t('store_prefix');
    final preview = order.lastMessage ?? '';

    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 92),
        backgroundColor: AppColors.primary,
        duration: const Duration(seconds: 5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        content: Row(
          children: [
            const Icon(
              Icons.mark_chat_unread_rounded,
              color: Color(0xFF38BDF8),
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${loc.t('new_message_from')} $sender · #${order.shortFolio}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                      color: Colors.white,
                    ),
                  ),
                  if (preview.isNotEmpty)
                    Text(
                      preview,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white70,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        action: SnackBarAction(
          label: loc.t('open_chat_btn'),
          textColor: const Color(0xFF38BDF8),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => OrderChatScreen(order: order),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocaleProvider>();

    // Lista ordenada de las 4 pantallas principales que viven dentro de `IndexedStack`.
    final screens = [
      ExploreScreen(
        onGoToDrops: () => setState(() => _currentIndex = 1),
      ),
      const DropsScreen(),
      const CustomLabScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      extendBody: true,
      // IndexedStack conserva el scroll y estado de las 4 pestañas al cambiar entre ellas.
      body: Stack(
        children: [
          IndexedStack(
            index: _currentIndex,
            children: screens,
          ),

          // Barra de navegación flotante estilo cristal (Floating Glass Pill)
          Positioned(
            left: 24,
            right: 24,
            bottom: 20,
            child: SafeArea(
              child: GlassContainer(
                borderRadius: 32,
                blur: 18,
                color: AppColors.primary.withValues(alpha: 0.82),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _navItem(Icons.grid_view_rounded, loc.t('nav_explore'), 0),
                    _navItem(Icons.bolt_rounded, loc.t('nav_drops'), 1),
                    _navItem(Icons.auto_awesome_rounded, loc.t('nav_lab'), 2),
                    _navItem(
                      Icons.person_outline_rounded,
                      loc.t('nav_profile'),
                      3,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Construye cada botón de la barra flotante expandiendo su texto cuando está activo.
  Widget _navItem(IconData icon, String label, int index) {
    final isSelected = _currentIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _currentIndex = index),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? Colors.white.withValues(alpha: 0.18)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 22,
              color: isSelected
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.55),
            ),
            if (isSelected) ...[
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
