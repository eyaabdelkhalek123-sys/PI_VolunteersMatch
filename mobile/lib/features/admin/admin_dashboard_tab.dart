import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_service.dart';
import '../../core/format.dart';
import '../../core/layout.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'admin_provider.dart';

class AdminDashboardTab extends ConsumerWidget {
  const AdminDashboardTab({super.key, required this.onGoTo});

  /// Permet de sauter vers un autre onglet (ex. : associations en attente).
  final ValueChanged<int> onGoTo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(adminStatsProvider);

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorBox(
        message: parseError(e),
        onRetry: () => ref.invalidate(adminStatsProvider),
      ),
      data: (s) {
        final rate = s['participation_rate'];
        final avg = s['reviews_avg'];
        final pending = (s['associations_pending'] ?? 0) as int;
        final cats = (s['events_by_category'] as List)
            .map((c) => Map<String, dynamic>.from(c))
            .toList();
        final maxCat = cats.fold<int>(
            1, (m, c) => (c['count'] as int) > m ? c['count'] as int : m);

        return PageBody(
          maxWidth: 800,
          child: RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(adminStatsProvider);
              await ref.read(adminStatsProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (pending > 0)
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: ListTile(
                      leading: const Icon(Icons.hourglass_top_rounded,
                          color: Color(0xFFB45309)),
                      title: Text(
                          '$pending association${pending > 1 ? 's' : ''} '
                              'en attente de validation',
                          style: const TextStyle(
                              color: Color(0xFFB45309),
                              fontWeight: FontWeight.w700)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => onGoTo(1),
                    ),
                  ),
                GridView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisExtent: 140,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  children: [
                    StatCard(
                        icon: Icons.volunteer_activism_rounded,
                        value: '${s['participants']}',
                        label: 'Bénévoles',
                        color: AppColors.primary),
                    StatCard(
                        icon: Icons.apartment_rounded,
                        value: '${s['associations']}',
                        label: 'Associations approuvées',
                        color: const Color(0xFF2563EB)),
                    StatCard(
                        icon: Icons.event_rounded,
                        value: '${s['events_total']}',
                        label: '${s['events_upcoming']} à venir · '
                            '${s['events_cancelled']} annulés',
                        color: const Color(0xFF7C3AED)),
                    StatCard(
                        icon: Icons.how_to_reg_rounded,
                        value: '${s['registrations_total']}',
                        label: 'Inscriptions actives',
                        color: const Color(0xFFB45309)),
                    StatCard(
                        icon: Icons.percent_rounded,
                        value: rate == null
                            ? '—'
                            : '${(rate as num).toStringAsFixed(1).replaceAll('.', ',')} %',
                        label: 'Taux de participation '
                            '(${s['present_total']}/${s['expected_total']})',
                        color: const Color(0xFF16A34A)),
                    StatCard(
                        icon: Icons.schedule_rounded,
                        value: fmtDuration((s['total_hours'] as num).toDouble()),
                        label: 'Heures de bénévolat validées',
                        color: AppColors.primaryDark),
                    StatCard(
                        icon: Icons.star_rounded,
                        value: avg == null
                            ? '—'
                            : (avg as num).toStringAsFixed(1).replaceAll('.', ','),
                        label: '${s['reviews_total']} avis',
                        color: AppColors.accent),
                    StatCard(
                        icon: Icons.flag_rounded,
                        value: '${s['reviews_reported']}',
                        label: 'Avis signalés',
                        color: AppColors.danger),
                  ],
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: cardDecoration(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Événements par catégorie',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 14),
                      if (cats.isEmpty)
                        const Text('Aucune catégorie.',
                            style: TextStyle(color: AppColors.muted)),
                      for (final c in cats)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(child: Text('${c['name']}')),
                                  Text('${c['count']}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700)),
                                ],
                              ),
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: (c['count'] as int) / maxCat,
                                  minHeight: 8,
                                  backgroundColor: AppColors.border,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
