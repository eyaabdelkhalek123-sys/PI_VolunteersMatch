import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_service.dart';
import '../../core/downloads.dart';
import '../../core/format.dart';
import '../../core/layout.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../models/registration.dart';
import '../events/event_card.dart';
import '../reviews/review_widgets.dart';
import '../reviews/reviews_provider.dart';
import 'registrations_provider.dart';

/// Mes inscriptions : onglet « À venir » et onglet « Historique ».
class MyRegistrationsPage extends ConsumerWidget {
  const MyRegistrationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Mes inscriptions'),
          bottom: const TabBar(tabs: [
            Tab(text: 'À venir'),
            Tab(text: 'Historique'),
          ]),
        ),
        body: const TabBarView(children: [
          _UpcomingTab(),
          _HistoryTab(),
        ]),
      ),
    );
  }
}

class _UpcomingTab extends ConsumerWidget {
  const _UpcomingTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myRegistrationsProvider);

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorBox(
        message: parseError(e),
        onRetry: () => ref.invalidate(myRegistrationsProvider),
      ),
      data: (all) {
        final now = DateTime.now();
        final items = all
            .where((r) =>
        r.status != 'cancelled' &&
            !r.event.cancelled &&
            r.event.end.isAfter(now))
            .toList();

        return PageBody(
          maxWidth: 760,
          child: RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(myRegistrationsProvider);
              await ref.read(myRegistrationsProvider.future);
            },
            child: items.isEmpty
                ? ListView(
              padding: const EdgeInsets.all(20),
              children: [
                EmptyState(
                  icon: Icons.event_available_outlined,
                  title: 'Aucune inscription à venir',
                  message:
                  'Parcourez les événements et inscrivez-vous à une mission.',
                  actionLabel: 'Voir les événements',
                  onAction: () => context.go('/participant'),
                ),
              ],
            )
                : ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) {
                final r = items[i];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    EventCard(
                      event: r.event,
                      onTap: () => context.push('/event/${r.event.id}'),
                      trailing: Pill(
                          registrationText(r.status, r.waitlistRank),
                          registrationColor(r.status)),
                    ),
                    if (r.status == 'rejected' &&
                        r.decisionReason.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                        child: Text(
                          'Motif du refus : ${r.decisionReason}',
                          style: TextStyle(
                              color: registrationColor('rejected'),
                              fontSize: 13),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _HistoryTab extends ConsumerWidget {
  const _HistoryTab();

  Future<void> _rate(BuildContext context, WidgetRef ref, Registration r) async {
    final input =
    await showReviewDialog(context, targetName: r.event.associationName);
    if (input == null) return;
    try {
      await createReview(
          eventId: r.event.id,
          targetId: r.event.associationId,
          rating: input.rating,
          comment: input.comment);
      ref.invalidate(historyProvider);
      ref.invalidate(givenReviewsProvider);
      ref.invalidate(pendingReviewsProvider);
      if (context.mounted) showSnack(context, 'Merci pour votre avis !');
    } catch (e) {
      if (context.mounted) showSnack(context, parseError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(historyProvider);

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorBox(
        message: parseError(e),
        onRetry: () => ref.invalidate(historyProvider),
      ),
      data: (h) => PageBody(
        maxWidth: 760,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(historyProvider);
            await ref.read(historyProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: headerGradient,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.schedule_rounded,
                        color: Colors.white, size: 36),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(fmtDuration(h.totalHours),
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 30,
                                  fontWeight: FontWeight.w800)),
                          Text(
                              'de bénévolat · ${h.attendedCount} mission'
                                  '${h.attendedCount > 1 ? 's' : ''}',
                              style: const TextStyle(color: Colors.white70)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Seules les présences confirmées par l’association sont '
                    'comptabilisées.',
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              const SizedBox(height: 16),
              if (h.items.isEmpty)
                const EmptyState(
                  icon: Icons.history_rounded,
                  title: 'Pas encore d’historique',
                  message:
                  'Vos missions terminées apparaîtront ici avec leur '
                      'attestation.',
                ),
              for (final r in h.items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _HistoryCard(
                    reg: r,
                    onRate: () => _rate(context, ref, r),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.reg, required this.onRate});
  final Registration reg;
  final VoidCallback onRate;

  @override
  Widget build(BuildContext context) {
    final r = reg;
    final color = attendanceColor(r.attendance);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EventCard(
          event: r.event,
          onTap: () => context.push('/event/${r.event.id}'),
          trailing: Pill(
              r.isPresent
                  ? 'Présent · ${fmtDuration(r.validatedHours)}'
                  : attendanceLabel(r.attendance),
              color),
        ),
        if (r.isPresent)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(44)),
                    onPressed: () => openDownload(
                        context, '/registrations/${r.id}/certificate-link/'),
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: const Text('Attestation'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: r.hasReviewed
                      ? const Center(
                      child: Pill('Avis envoyé', AppColors.primary))
                      : FilledButton.icon(
                    style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(44)),
                    onPressed: onRate,
                    icon: const Icon(Icons.star_outline_rounded),
                    label: const Text('Noter'),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
