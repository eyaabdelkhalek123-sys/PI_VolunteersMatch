import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_service.dart';
import '../../core/layout.dart';
import '../../core/rating.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../reviews/review_widgets.dart';
import '../reviews/reviews_provider.dart';
import 'event_card.dart';
import 'events_provider.dart';

class AssociationProfilePage extends ConsumerWidget {
  const AssociationProfilePage({super.key, required this.associationId});
  final int associationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(associationProvider(associationId));
    final events = ref.watch(associationEventsProvider(associationId));
    final reviews = ref.watch(publicProfileProvider(associationId));

    return Scaffold(
      appBar: AppBar(title: const Text('Profil de l’association')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorBox(
          message: parseError(e),
          onRetry: () => ref.invalidate(associationProvider(associationId)),
        ),
        data: (a) {
          final name = (a['name'] ?? '').toString();
          String line(String key) => (a[key] ?? '').toString();
          return PageBody(
            maxWidth: 760,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: cardDecoration(),
                  child: Column(
                    children: [
                      PersonAvatar(
                          name: name, photoUrl: line('photo'), radius: 38),
                      const SizedBox(height: 14),
                      Text(name,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 22, fontWeight: FontWeight.w800)),
                      if (line('city').isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(line('city'),
                              style: const TextStyle(color: AppColors.muted)),
                        ),
                      const SizedBox(height: 10),
                      RatingSummaryRow(
                        avg: (a['rating_avg'] as num?)?.toDouble(),
                        count: (a['rating_count'] as int?) ?? 0,
                      ),
                      if (line('domains').isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              for (final d in line('domains').split(','))
                                if (d.trim().isNotEmpty)
                                  Pill(d.trim(), AppColors.primary),
                            ],
                          ),
                        ),
                      if (line('description').isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Text(line('description'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(height: 1.5)),
                      ],
                      if (line('website').isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(line('website'),
                            style: const TextStyle(color: AppColors.primary)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const Text('Événements à venir',
                    style:
                    TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                events.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (e, _) => ErrorBox(message: parseError(e)),
                  data: (list) => list.isEmpty
                      ? const EmptyState(
                    icon: Icons.event_busy_rounded,
                    title: 'Aucun événement à venir',
                    message: 'Cette association n’a pas de mission prévue.',
                  )
                      : Column(
                    children: [
                      for (final e in list)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: EventCard(
                            event: e,
                            onTap: () => context.push('/event/${e.id}'),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const Text('Avis des bénévoles',
                    style:
                    TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                reviews.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (e, _) => ErrorBox(message: parseError(e)),
                  data: (p) => ReviewList(reviews: p.reviews),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
