import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_service.dart';
import '../../core/downloads.dart';
import '../../core/format.dart';
import '../../core/layout.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../auth/auth_provider.dart';
import 'admin_categories_page.dart';
import 'admin_provider.dart';

class AdminMoreTab extends ConsumerWidget {
  const AdminMoreTab({super.key});

  void _push(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  Future<void> _reminders(BuildContext context) async {
    try {
      final n = await sendReminders();
      if (context.mounted) {
        showSnack(context, n == 0
            ? 'Aucun rappel à envoyer (déjà envoyés ou aucun événement demain).'
            : '$n rappel(s) envoyé(s).');
      }
    } catch (e) {
      if (context.mounted) showSnack(context, parseError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget tile(IconData icon, String title, String subtitle, VoidCallback onTap) =>
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: cardDecoration(),
          child: ListTile(
            leading: Icon(icon, color: AppColors.primary),
            title: Text(title,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(subtitle),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: onTap,
          ),
        );

    return PageBody(
      maxWidth: 700,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          tile(Icons.category_outlined, 'Catégories d’événements',
              'Ajouter, modifier ou supprimer',
                  () => _push(context, const AdminCategoriesPage())),
          tile(Icons.download_rounded, 'Exports',
              'Utilisateurs, événements, inscriptions (CSV / Excel)',
                  () => _push(context, const AdminExportsPage())),
          tile(Icons.workspace_premium_outlined, 'Attestations de bénévolat',
              'Générer le PDF d’une participation',
                  () => _push(context, const AdminAttestationsPage())),
          tile(Icons.alarm_rounded, 'Envoyer les rappels',
              'Rappel « la veille » aux bénévoles confirmés',
                  () => _reminders(context)),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => ref.read(authProvider.notifier).logout(),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Se déconnecter'),
          ),
        ],
      ),
    );
  }
}

class AdminExportsPage extends StatelessWidget {
  const AdminExportsPage({super.key});

  @override
  Widget build(BuildContext context) {
    const items = [
      ('users', 'Utilisateurs', Icons.people_outline_rounded),
      ('events', 'Événements', Icons.event_outlined),
      ('registrations', 'Inscriptions et présences', Icons.how_to_reg_outlined),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Exports')),
      body: PageBody(
        maxWidth: 700,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
                'Le fichier se télécharge dans votre navigateur.',
                style: TextStyle(color: AppColors.muted)),
            const SizedBox(height: 16),
            for (final it in items)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: cardDecoration(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(it.$3, color: AppColors.primary),
                        const SizedBox(width: 10),
                        Text(it.$2,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 16)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(44)),
                            onPressed: () => openDownload(
                                context, '/admin/exports/${it.$1}/',
                                query: {'fmt': 'csv'}),
                            icon: const Icon(Icons.description_outlined),
                            label: const Text('CSV'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(44)),
                            onPressed: () => openDownload(
                                context, '/admin/exports/${it.$1}/',
                                query: {'fmt': 'xlsx'}),
                            icon: const Icon(Icons.table_chart_outlined),
                            label: const Text('Excel'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class AdminAttestationsPage extends ConsumerStatefulWidget {
  const AdminAttestationsPage({super.key});

  @override
  ConsumerState<AdminAttestationsPage> createState() =>
      _AdminAttestationsPageState();
}

class _AdminAttestationsPageState extends ConsumerState<AdminAttestationsPage> {
  Timer? _timer;
  String _q = '';

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(adminAttestationsProvider(_q));

    return Scaffold(
      appBar: AppBar(title: const Text('Attestations')),
      body: PageBody(
        maxWidth: 760,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: TextField(
                onChanged: (v) {
                  _timer?.cancel();
                  _timer = Timer(const Duration(milliseconds: 400),
                          () => setState(() => _q = v.trim()));
                },
                decoration: const InputDecoration(
                  hintText: 'Bénévole ou événement…',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
            ),
            Expanded(
              child: async.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => ErrorBox(
                  message: parseError(e),
                  onRetry: () => ref.invalidate(adminAttestationsProvider(_q)),
                ),
                data: (list) => ListView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  children: [
                    if (list.isEmpty)
                      const EmptyState(
                        icon: Icons.workspace_premium_outlined,
                        title: 'Aucune participation',
                        message:
                        'Seules les présences confirmées donnent droit à une attestation.',
                      ),
                    for (final r in list)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: cardDecoration(),
                        child: ListTile(
                          title: Text('${r['participant']}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700)),
                          subtitle: Text(
                              '${r['event_title']} · ${r['association']}\n'
                                  '${fmtDate(DateTime.parse('${r['event_start']}').toLocal())}'
                                  ' · ${fmtDuration((r['hours'] as num).toDouble())}'),
                          isThreeLine: true,
                          trailing: IconButton(
                            tooltip: 'Télécharger le PDF',
                            icon: const Icon(Icons.picture_as_pdf_outlined,
                                color: AppColors.primary),
                            onPressed: () => openDownload(context,
                                '/registrations/${r['id']}/certificate-link/'),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
