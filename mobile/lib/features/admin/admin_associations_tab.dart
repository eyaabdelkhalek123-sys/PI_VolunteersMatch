import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_service.dart';
import '../../core/layout.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../events/event_card.dart';
import 'admin_provider.dart';

const _filters = {
  'pending': 'En attente',
  'rejected': 'Refusées',
  'approved': 'Approuvées',
};

class AdminAssociationsTab extends ConsumerStatefulWidget {
  const AdminAssociationsTab({super.key});

  @override
  ConsumerState<AdminAssociationsTab> createState() =>
      _AdminAssociationsTabState();
}

class _AdminAssociationsTabState extends ConsumerState<AdminAssociationsTab> {
  String _status = 'pending';

  void _refresh() {
    for (final s in _filters.keys) {
      ref.invalidate(adminAssociationsProvider(s));
    }
    ref.invalidate(adminStatsProvider);
  }

  Future<void> _approve(Json a) async {
    try {
      await approveAssociation(a['id']);
      _refresh();
      if (mounted) {
        showSnack(context, '${a['name']} est approuvée : e-mail envoyé.');
      }
    } catch (e) {
      if (mounted) showSnack(context, parseError(e), error: true);
    }
  }

  Future<void> _reject(Json a) async {
    final ctl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Refuser ${a['name']} ?'),
        content: TextField(
          controller: ctl,
          maxLength: 255,
          maxLines: 3,
          autofocus: true,
          decoration: const InputDecoration(
              hintText: 'Motif du refus (obligatoire, envoyé par e-mail)'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, ctl.text.trim()),
              child: const Text('Refuser',
                  style: TextStyle(color: AppColors.danger))),
        ],
      ),
    );
    ctl.dispose();
    if (reason == null) return;
    if (reason.isEmpty) {
      if (mounted) showSnack(context, 'Le motif est obligatoire.', error: true);
      return;
    }
    try {
      await rejectAssociation(a['id'], reason);
      _refresh();
      if (mounted) showSnack(context, 'Demande refusée : e-mail envoyé.');
    } catch (e) {
      if (mounted) showSnack(context, parseError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(adminAssociationsProvider(_status));

    return PageBody(
      maxWidth: 800,
      child: Column(
        children: [
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              children: [
                for (final e in _filters.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(e.value),
                      selected: _status == e.key,
                      onSelected: (_) => setState(() => _status = e.key),
                      selectedColor: const Color(0xFFCCFBF1),
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: AppColors.border),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => ErrorBox(
                message: parseError(e),
                onRetry: () => ref.invalidate(adminAssociationsProvider(_status)),
              ),
              data: (list) => RefreshIndicator(
                onRefresh: () async {
                  _refresh();
                  await ref.read(adminAssociationsProvider(_status).future);
                },
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    if (list.isEmpty)
                      EmptyState(
                        icon: Icons.verified_outlined,
                        title: 'Aucune association',
                        message: _status == 'pending'
                            ? 'Aucune demande en attente de validation.'
                            : 'Rien à afficher dans cette liste.',
                      ),
                    for (final a in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _AssoCard(
                          a: a,
                          onApprove: () => _approve(a),
                          onReject: () => _reject(a),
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

class _AssoCard extends StatelessWidget {
  const _AssoCard(
      {required this.a, required this.onApprove, required this.onReject});
  final Json a;
  final VoidCallback onApprove, onReject;

  Widget _row(IconData icon, String? value) {
    if (value == null || value.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: AppColors.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(value,
                style: const TextStyle(color: AppColors.muted, fontSize: 13)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = a['state'] as String;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('${a['name']}',
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w800)),
              ),
              Pill(
                  switch (state) {
                    'approved' => 'Approuvée',
                    'rejected' => 'Refusée',
                    _ => 'En attente',
                  },
                  switch (state) {
                    'approved' => const Color(0xFF16A34A),
                    'rejected' => AppColors.danger,
                    _ => const Color(0xFFB45309),
                  }),
            ],
          ),
          _row(Icons.mail_outline_rounded, a['email']),
          _row(Icons.phone_outlined, a['phone']),
          _row(Icons.location_on_outlined,
              [a['address'], a['city']]
                  .map((x) => (x ?? '').toString().trim())
                  .where((x) => x.isNotEmpty)
                  .join(', ')),
          _row(Icons.badge_outlined, a['registration_number']),
          _row(Icons.category_outlined, a['domains']),
          _row(Icons.person_outline_rounded, a['contact']),
          _row(Icons.notes_rounded, a['description']),
          if (state == 'rejected')
            _row(Icons.block_rounded, 'Motif : ${a['rejection_reason']}'),
          ...[
            const SizedBox(height: 14),
            Row(
              children: [
                if (state != 'rejected')
                  Expanded(
                    child: OutlinedButton(
                      onPressed: onReject,
                      style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.danger,
                          minimumSize: const Size.fromHeight(44)),
                      child: Text(state == 'approved' ? 'Révoquer' : 'Refuser'),
                    ),
                  ),
                if (state != 'rejected' && state != 'approved')
                  const SizedBox(width: 12),
                if (state != 'approved')
                  Expanded(
                    child: FilledButton(
                      onPressed: onApprove,
                      style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(44)),
                      child: const Text('Approuver'),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
