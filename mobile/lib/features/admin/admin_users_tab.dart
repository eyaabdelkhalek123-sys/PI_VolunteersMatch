import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_service.dart';
import '../../core/layout.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../events/event_card.dart';
import 'admin_provider.dart';

const _roles = {
  '': 'Tous',
  'participant': 'Bénévoles',
  'association': 'Associations',
  'admin': 'Admins',
};

class AdminUsersTab extends ConsumerStatefulWidget {
  const AdminUsersTab({super.key});

  @override
  ConsumerState<AdminUsersTab> createState() => _AdminUsersTabState();
}

class _AdminUsersTabState extends ConsumerState<AdminUsersTab> {
  final _search = TextEditingController();
  Timer? _timer;
  String _q = '';
  String _role = '';
  bool _blockedOnly = false;

  (String, String, bool) get _key => (_q, _role, _blockedOnly);

  @override
  void dispose() {
    _timer?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _refresh() => ref.invalidate(adminUsersProvider(_key));

  Future<void> _run(Future<void> Function() action, String success) async {
    try {
      await action();
      _refresh();
      if (mounted) showSnack(context, success);
    } catch (e) {
      if (mounted) showSnack(context, parseError(e), error: true);
    }
  }

  Future<void> _edit(Json u) async {
    final isAsso = u['role'] == 'association';
    final c = {
      'first_name': TextEditingController(text: u['first_name'] ?? ''),
      'last_name': TextEditingController(text: u['last_name'] ?? ''),
      'phone': TextEditingController(text: u['phone'] ?? ''),
      'city': TextEditingController(text: u['city'] ?? ''),
      'organization_name':
      TextEditingController(text: u['organization_name'] ?? ''),
    };
    Widget field(String k, String label) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
          controller: c[k], decoration: InputDecoration(labelText: label)),
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Modifier ${u['email']}'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isAsso) field('organization_name', 'Nom de l’association'),
                field('first_name', 'Prénom'),
                field('last_name', 'Nom'),
                field('phone', 'Téléphone'),
                field('city', 'Ville'),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Enregistrer')),
        ],
      ),
    );
    final data = <String, dynamic>{
      for (final e in c.entries) e.key: e.value.text.trim(),
    };
    for (final x in c.values) {
      x.dispose();
    }
    if (ok != true) return;
    await _run(() => updateUser(u['id'], data), 'Compte modifié.');
  }

  Future<void> _delete(Json u) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer ce compte ?'),
        content: Text(
            '${u['email']} et toutes ses données (inscriptions, événements, '
                'avis) seront supprimés définitivement.'),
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
    await _run(() => deleteUser(u['id']), 'Compte supprimé.');
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(adminUsersProvider(_key));

    return PageBody(
      maxWidth: 800,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: TextField(
              controller: _search,
              onChanged: (v) {
                _timer?.cancel();
                _timer = Timer(const Duration(milliseconds: 400),
                        () => setState(() => _q = v.trim()));
              },
              decoration: const InputDecoration(
                hintText: 'Rechercher par nom ou e-mail…',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ),
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              children: [
                for (final e in _roles.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(e.value),
                      selected: _role == e.key,
                      onSelected: (_) => setState(() => _role = e.key),
                      selectedColor: const Color(0xFFCCFBF1),
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: AppColors.border),
                    ),
                  ),
                FilterChip(
                  label: const Text('Bloqués'),
                  selected: _blockedOnly,
                  onSelected: (v) => setState(() => _blockedOnly = v),
                  selectedColor: const Color(0xFFFEE2E2),
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: AppColors.border),
                ),
              ],
            ),
          ),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => ErrorBox(
                  message: parseError(e), onRetry: _refresh),
              data: (list) => RefreshIndicator(
                onRefresh: () async {
                  _refresh();
                  await ref.read(adminUsersProvider(_key).future);
                },
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    if (list.isEmpty)
                      const EmptyState(
                        icon: Icons.person_search_outlined,
                        title: 'Aucun compte trouvé',
                        message: 'Modifiez la recherche ou les filtres.',
                      ),
                    for (final u in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _UserTile(
                          u: u,
                          onEdit: () => _edit(u),
                          onToggleBlock: () => _run(
                                  () => setUserBlocked(
                                  u['id'], u['is_active'] == true),
                              u['is_active'] == true
                                  ? 'Compte bloqué.'
                                  : 'Compte débloqué.'),
                          onDelete: () => _delete(u),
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

class _UserTile extends StatelessWidget {
  const _UserTile({
    required this.u,
    required this.onEdit,
    required this.onToggleBlock,
    required this.onDelete,
  });
  final Json u;
  final VoidCallback onEdit, onToggleBlock, onDelete;

  @override
  Widget build(BuildContext context) {
    final blocked = u['is_active'] != true;
    final role = switch (u['role']) {
      'association' => 'Association',
      'admin' => 'Admin',
      _ => 'Bénévole',
    };
    return Container(
      decoration: cardDecoration(),
      child: ListTile(
        leading: PersonAvatar(name: '${u['name']}', radius: 22),
        title: Row(
          children: [
            Flexible(
              child: Text('${u['name']}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 8),
            Pill(role, AppColors.primary),
            if (blocked) ...[
              const SizedBox(width: 6),
              const Pill('Bloqué', AppColors.danger),
            ],
          ],
        ),
        subtitle: Text('${u['email']}'
            '${(u['city'] ?? '').toString().isEmpty ? '' : ' · ${u['city']}'}'),
        trailing: PopupMenuButton<String>(
          onSelected: (v) {
            switch (v) {
              case 'edit':
                onEdit();
              case 'block':
                onToggleBlock();
              default:
                onDelete();
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'edit', child: Text('Modifier')),
            PopupMenuItem(
                value: 'block', child: Text(blocked ? 'Débloquer' : 'Bloquer')),
            const PopupMenuItem(
                value: 'delete',
                child: Text('Supprimer',
                    style: TextStyle(color: AppColors.danger))),
          ],
        ),
      ),
    );
  }
}
