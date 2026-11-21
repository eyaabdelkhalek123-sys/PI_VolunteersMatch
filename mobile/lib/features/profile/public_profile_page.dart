import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_service.dart';
import '../../core/format.dart';
import '../../core/layout.dart';
import '../../core/rating.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../events/event_card.dart';
import '../reviews/review_widgets.dart';
import '../reviews/reviews_provider.dart';

/// Profil public d'un bénévole (vu par une association) : pas d'e-mail ni de
/// téléphone ; avec note moyenne, heures et avis reçus.
class PublicProfilePage extends ConsumerWidget {
  const PublicProfilePage({super.key, required this.userId});
  final int userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(publicProfileProvider(userId));

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorBox(
          message: parseError(e),
          onRetry: () => ref.invalidate(publicProfileProvider(userId)),
        ),
        data: (p) => PageBody(
          maxWidth: 760,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: cardDecoration(),
                child: Column(
                  children: [
                    PersonAvatar(name: p.name, photoUrl: p.photoUrl, radius: 40),
                    const SizedBox(height: 14),
                    Text(p.name,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 22, fontWeight: FontWeight.w800)),
                    if (p.city.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(p.city,
                            style: const TextStyle(color: AppColors.muted)),
                      ),
                    const SizedBox(height: 10),
                    RatingSummaryRow(avg: p.ratingAvg, count: p.ratingCount),
                    if (!p.isAssociation) ...[
                      const SizedBox(height: 12),
                      Pill('${fmtDuration(p.totalHours)} de bénévolat',
                          AppColors.primary),
                      if (p.skills.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            for (final s in p.skills.split(','))
                              if (s.trim().isNotEmpty)
                                Pill(s.trim(), const Color(0xFF2563EB)),
                          ],
                        ),
                      ],
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const Text('Avis reçus',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              ReviewList(reviews: p.reviews),
            ],
          ),
        ),
      ),
    );
  }
}
