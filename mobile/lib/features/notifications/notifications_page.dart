import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_service.dart';
import '../../core/format.dart';
import '../../core/layout.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../models/notification.dart';
import '../auth/auth_provider.dart';
import 'notifications_provider.dart';

class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});

  Future<void> _open(
      BuildContext context, WidgetRef ref, AppNotification n) async {
    if (!n.isRead) {
      try {
        await markNotificationRead(n.id);
      } catch (_) {}
      ref.invalidate(notificationsProvider);
      ref.invalidate(unreadCountProvider);
    }
    if (!context.mounted) return;
    final user = ref.read(authProvider).user;
    final isAsso = user?.isAssociation ?? false;
    if (n.kind == 'review') {
      context.push('/reviews');
    } else if (n.eventId != null) {
      // L'association gère les inscriptions ; le bénévole voit l'événement.
      if (isAsso && (n.kind == 'new_request' || n.kind == 'unregistered')) {
        context.push('/manage/registrations/${n.eventId}');
      } else {
        context.push('/event/${n.eventId}');
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(notificationsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          TextButton(
            onPressed: () async {
              try {
                await markAllNotificationsRead();
                ref.invalidate(notificationsProvider);
                ref.invalidate(unreadCountProvider);
              } catch (e) {
                if (context.mounted) {
                  showSnack(context, parseError(e), error: true);
                }
              }
            },
            child: const Text('Tout marquer lu'),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorBox(
          message: parseError(e),
          onRetry: () => ref.invalidate(notificationsProvider),
        ),
        data: (data) => PageBody(
          maxWidth: 760,
          child: RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(notificationsProvider);
              await ref.read(notificationsProvider.future);
            },
            child: data.items.isEmpty
                ? ListView(
              padding: const EdgeInsets.all(20),
              children: const [
                EmptyState(
                  icon: Icons.notifications_off_outlined,
                  title: 'Aucune notification',
                  message:
                  'Les confirmations, rappels et changements '
                      'd’événements apparaîtront ici.',
                ),
              ],
            )
                : ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: data.items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final n = data.items[i];
                return Container(
                  decoration: cardDecoration().copyWith(
                    color: n.isRead
                        ? Colors.white
                        : const Color(0xFFF0FDFA),
                  ),
                  child: ListTile(
                    onTap: () => _open(context, ref, n),
                    leading: CircleAvatar(
                      backgroundColor: n.color.withAlpha(28),
                      child: Icon(n.icon, color: n.color),
                    ),
                    title: Text(n.title,
                        style: TextStyle(
                            fontWeight: n.isRead
                                ? FontWeight.w600
                                : FontWeight.w800)),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(n.message),
                          const SizedBox(height: 4),
                          Text(fmtDateTime(n.createdAt),
                              style: const TextStyle(
                                  color: AppColors.muted, fontSize: 12)),
                        ],
                      ),
                    ),
                    isThreeLine: true,
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
