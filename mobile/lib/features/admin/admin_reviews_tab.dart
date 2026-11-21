import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_service.dart';
import '../../core/format.dart';
import '../../core/layout.dart';
import '../../core/rating.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../events/event_card.dart';
import 'admin_provider.dart';

class AdminReviewsTab extends ConsumerStatefulWidget {
  const AdminReviewsTab({super.key});

  @override
  ConsumerState<AdminReviewsTab> createState() => _AdminReviewsTabState();
}

class _AdminReviewsTabState extends ConsumerState<AdminReviewsTab> {
  bool _reportedOnly = true;

  void _refresh() {
    ref.invalidate(adminReviewsProvider(true));
    ref.invalidate(adminReviewsProvider(false));
    ref.invalidate(adminStatsProvider);
  }

  Future<void> _run(Future<void> Function() action, String success) async {
    try {
      await action();
      _refresh();
      if (mounted) showSnack(context, success);
    } catch (e) {
      if (mounted) showSnack(context, parseError(e), error: true);
    }
  }

  Future<void> _delete(Json r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer cet avis ?'),
        content: const Text('Cette action est définitive.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Supprimer',
                  style: TextStyle(color: AppColors.danger))),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() => deleteReviewAdmin(r['id']), 'Avis supprimé.');
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(adminReviewsProvider(_reportedOnly));

    return PageBody(
      maxWidth: 800,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('Signalés'),
                  selected: _reportedOnly,
                  onSelected: (_) => setState(() => _reportedOnly = true),
                  selectedColor: const Color(0xFFFEE2E2),
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: AppColors.border),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Tous les avis'),
                  selected: !_reportedOnly,
                  onSelected: (_) => setState(() => _reportedOnly = false),
                  selectedColor: const Color(0xFFCCFBF1),
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: AppColors.border),
                ),
              ],
            ),
          ),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) =>
                  ErrorBox(message: parseError(e), onRetry: _refresh),
              data: (list) => RefreshIndicator(
                onRefresh: () async {
                  _refresh();
                  await ref.read(adminReviewsProvider(_reportedOnly).future);
                },
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    if (list.isEmpty)
                      EmptyState(
                        icon: Icons.verified_user_outlined,
                        title: _reportedOnly ? 'Aucun avis signalé' : 'Aucun avis',
                        message: 'Rien à modérer pour le moment.',
                      ),
                    for (final r in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _ReviewCard(
                          r: r,
                          onDelete: () => _delete(r),
                          onDismiss: () => _run(
                                  () => dismissReport(r['id']),
                              'Signalement levé : l’avis est conservé.'),
                        ),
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
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard(
      {required this.r, required this.onDelete, required this.onDismiss});
  final Json r;
  final VoidCallback onDelete, onDismiss;

  @override
  Widget build(BuildContext context) {
    final reported = r['reported'] == true;
    final created = DateTime.tryParse('${r['created_at']}')?.toLocal();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('${r['author_name']} → ${r['target_name']}',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15)),
              ),
              if (reported) const Pill('Signalé', AppColors.danger),
            ],
          ),
          const SizedBox(height: 4),
          StarRating(value: ((r['rating'] ?? 0) as num).toDouble()),
          if ('${r['comment']}'.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('${r['comment']}', style: const TextStyle(height: 1.4)),
          ],
          const SizedBox(height: 8),
          Text(
              '${r['event_title']}'
                  '${created == null ? '' : ' · ${fmtDate(created)}'}',
              style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          if (reported && '${r['report_reason']}'.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Motif du signalement : ${r['report_reason']}',
                style: const TextStyle(color: AppColors.danger, fontSize: 13)),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              if (reported)
                Expanded(
                  child: OutlinedButton(
                    onPressed: onDismiss,
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(44)),
                    child: const Text('Garder l’avis'),
                  ),
                ),
              if (reported) const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: onDelete,
                  style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                      backgroundColor: AppColors.danger),
                  child: const Text('Supprimer'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
