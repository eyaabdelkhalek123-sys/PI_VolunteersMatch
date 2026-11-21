import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_service.dart';
import '../../core/layout.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../models/event.dart';
import '../notifications/notification_bell.dart';
import '../events/event_card.dart';
import '../events/events_provider.dart';

Future<void> _cancelEvent(
    BuildContext context, WidgetRef ref, EventItem e) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Annuler cet événement ?'),
      content: const Text(
          'L’événement sera marqué comme annulé et ne pourra plus être modifié.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Retour')),
        TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Annuler l’événement',
                style: TextStyle(color: AppColors.danger))),
      ],
    ),
  );
  if (ok != true) return;
  try {
    await ApiService.instance.dio.post('/events/${e.id}/cancel/');
    ref.invalidate(myEventsProvider);
    if (context.mounted) showSnack(context, 'Événement annulé');
  } catch (err) {
    if (context.mounted) showSnack(context, parseError(err), error: true);
  }
}

class MyEventsPage extends ConsumerWidget {
  const MyEventsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myEventsProvider);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Mes événements'),
          actions: [
            const NotificationBell(),
            IconButton(
              tooltip: 'Mon profil',
              onPressed: () => context.push('/profile'),
              icon: const Icon(Icons.account_circle_outlined),
            ),
          ],
          bottom: const TabBar(tabs: [
            Tab(text: 'À venir'),
            Tab(text: 'Historique'),
          ]),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => context.push('/manage/new'),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Créer un événement'),
        ),
        body: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ErrorBox(
            message: parseError(e),
            onRetry: () => ref.invalidate(myEventsProvider),
          ),
          data: (list) {
            final now = DateTime.now();
            final upcoming = list
                .where((e) => !e.cancelled && e.end.isAfter(now))
                .toList()
              ..sort((a, b) => a.start.compareTo(b.start));
            final history = list
                .where((e) => e.cancelled || !e.end.isAfter(now))
                .toList();
            return TabBarView(children: [
              _EventList(events: upcoming, upcoming: true),
              _EventList(events: history, upcoming: false),
            ]);
          },
        ),
      ),
    );
  }
}

class _EventList extends ConsumerWidget {
  const _EventList({required this.events, required this.upcoming});
  final List<EventItem> events;
  final bool upcoming;

  Widget? _menu(BuildContext context, WidgetRef ref, EventItem e) {
    // Un événement annulé n'a plus d'action possible
    if (e.cancelled) return null;
    return PopupMenuButton<String>(
      onSelected: (v) {
        switch (v) {
          case 'requests':
            context.push('/manage/registrations/${e.id}');
          case 'attendance':
            context.push('/manage/attendance/${e.id}');
          case 'edit':
            context.push('/manage/edit/${e.id}');
          default:
            _cancelEvent(context, ref, e);
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(
            value: 'requests', child: Text('Demandes d’inscription')),
        const PopupMenuItem(value: 'attendance', child: Text('Présences')),
        if (upcoming) ...const [
          PopupMenuItem(value: 'edit', child: Text('Modifier')),
          PopupMenuItem(value: 'cancel', child: Text('Annuler l’événement')),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PageBody(
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(myEventsProvider);
          await ref.read(myEventsProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
          children: [
            if (events.isEmpty)
              EmptyState(
                icon: upcoming
                    ? Icons.add_circle_outline_rounded
                    : Icons.history_rounded,
                title: upcoming
                    ? 'Aucun événement à venir'
                    : 'Aucun événement passé',
                message: upcoming
                    ? 'Créez votre première mission pour trouver des bénévoles.'
                    : 'Vos événements terminés ou annulés apparaîtront ici.',
              ),
            for (final e in events)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: EventCard(
                  event: e,
                  onTap: () => context.push('/event/${e.id}'),
                  trailing: _menu(context, ref, e),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
