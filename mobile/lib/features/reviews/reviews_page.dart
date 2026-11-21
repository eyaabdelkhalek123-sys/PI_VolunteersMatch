import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_service.dart';
import '../../core/format.dart';
import '../../core/layout.dart';
import '../../core/rating.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../auth/auth_provider.dart';
import '../events/event_card.dart';
import '../participant/registrations_provider.dart';
import 'review_widgets.dart';
import 'reviews_provider.dart';

/// « Mes avis » : à donner, donnés (modifiables) et reçus (signalables).
class ReviewsPage extends ConsumerWidget {
  const ReviewsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Mes avis'),
          bottom: const TabBar(tabs: [
            Tab(text: 'À donner'),
            Tab(text: 'Donnés'),
            Tab(text: 'Reçus'),
          ]),
        ),
        body: const PageBody(
          maxWidth: 760,
          child: TabBarView(children: [
            _PendingTab(),
            _GivenTab(),
            _ReceivedTab(),
          ]),
        ),
      ),
    );
  }
}

void _refreshAll(WidgetRef ref) {
  ref.invalidate(pendingReviewsProvider);
  ref.invalidate(givenReviewsProvider);
  ref.invalidate(historyProvider);
  final me = ref.read(authProvider).user;
  if (me != null) ref.invalidate(publicProfileProvider(me.id));
}

class _PendingTab extends ConsumerWidget {
  const _PendingTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(pendingReviewsProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorBox(
        message: parseError(e),
        onRetry: () => ref.invalidate(pendingReviewsProvider),
      ),
      data: (list) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (list.isEmpty)
            const EmptyState(
              icon: Icons.rate_review_outlined,
              title: 'Rien à noter',
              message:
              'Après une mission avec présence confirmée, vous pourrez '
                  'laisser un avis ici.',
            ),
          for (final p in list)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: cardDecoration(),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.targetName,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 15)),
                        const SizedBox(height: 2),
                        Text('${p.eventTitle} · ${fmtDate(p.eventStart)}',
                            style: const TextStyle(
                                color: AppColors.muted, fontSize: 12)),
                      ],
                    ),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                        minimumSize: const Size(90, 40)),
                    onPressed: () async {
                      final input = await showReviewDialog(context,
                          targetName: p.targetName);
                      if (input == null) return;
                      try {
                        await createReview(
                            eventId: p.eventId,
                            targetId: p.targetId,
                            rating: input.rating,
                            comment: input.comment);
                        _refreshAll(ref);
                        if (context.mounted) {
                          showSnack(context, 'Merci pour votre avis !');
                        }
                      } catch (e) {
                        if (context.mounted) {
                          showSnack(context, parseError(e), error: true);
                        }
                      }
                    },
                    child: const Text('Noter'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _GivenTab extends ConsumerWidget {
  const _GivenTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(givenReviewsProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorBox(
        message: parseError(e),
        onRetry: () => ref.invalidate(givenReviewsProvider),
      ),
      data: (list) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (list.isEmpty)
            const EmptyState(
              icon: Icons.edit_note_rounded,
              title: 'Aucun avis donné',
              message: 'Vos avis apparaîtront ici ; vous pourrez les modifier '
                  'ou les supprimer.',
            ),
          for (final r in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ReviewTile(
                review: r,
                showTarget: true,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Modifier',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () async {
                        final input = await showReviewDialog(context,
                            targetName: r.targetName,
                            initialRating: r.rating,
                            initialComment: r.comment);
                        if (input == null) return;
                        try {
                          await updateReview(r.id,
                              rating: input.rating, comment: input.comment);
                          _refreshAll(ref);
                          if (context.mounted) {
                            showSnack(context, 'Avis modifié.');
                          }
                        } catch (e) {
                          if (context.mounted) {
                            showSnack(context, parseError(e), error: true);
                          }
                        }
                      },
                    ),
                    IconButton(
                      tooltip: 'Supprimer',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.delete_outline_rounded,
                          color: AppColors.danger),
                      onPressed: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Supprimer cet avis ?'),
                            actions: [
                              TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: const Text('Non')),
                              TextButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const Text('Supprimer',
                                      style: TextStyle(
                                          color: AppColors.danger))),
                            ],
                          ),
                        );
                        if (ok != true) return;
                        try {
                          await deleteReview(r.id);
                          _refreshAll(ref);
                        } catch (e) {
                          if (context.mounted) {
                            showSnack(context, parseError(e), error: true);
                          }
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ReceivedTab extends ConsumerWidget {
  const _ReceivedTab();

  Future<void> _report(BuildContext context, WidgetRef ref, int id) async {
    final ctl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Signaler cet avis'),
        content: TextField(
          controller: ctl,
          maxLength: 255,
          maxLines: 3,
          decoration: const InputDecoration(
              hintText: 'Pourquoi cet avis est-il abusif ?'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, ctl.text.trim()),
              child: const Text('Signaler')),
        ],
      ),
    );
    ctl.dispose();
    if (reason == null) return;
    try {
      await reportReview(id, reason);
      _refreshAll(ref);
      if (context.mounted) {
        showSnack(context, 'Avis signalé : l’administrateur va l’examiner.');
      }
    } catch (e) {
      if (context.mounted) showSnack(context, parseError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(authProvider).user;
    if (me == null) return const SizedBox.shrink();
    final async = ref.watch(publicProfileProvider(me.id));
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorBox(
        message: parseError(e),
        onRetry: () => ref.invalidate(publicProfileProvider(me.id)),
      ),
      data: (p) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
              child: RatingSummaryRow(avg: p.ratingAvg, count: p.ratingCount)),
          const SizedBox(height: 16),
          if (p.reviews.isEmpty)
            const EmptyState(
              icon: Icons.star_outline_rounded,
              title: 'Aucun avis reçu',
              message: 'Vos avis reçus apparaîtront ici.',
            ),
          for (final r in p.reviews)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ReviewTile(
                review: r,
                footer: Align(
                  alignment: Alignment.centerRight,
                  child: r.reported
                      ? const Pill('Signalé', Color(0xFFB45309))
                      : TextButton.icon(
                    onPressed: () => _report(context, ref, r.id),
                    icon: const Icon(Icons.flag_outlined, size: 18),
                    label: const Text('Signaler'),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
