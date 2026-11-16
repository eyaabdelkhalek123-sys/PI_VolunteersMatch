import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_service.dart';
import '../../core/layout.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../models/event.dart';
import '../auth/auth_provider.dart';
import '../events/events_provider.dart';

class AdminPage extends ConsumerWidget {
  const AdminPage({super.key});

  Future<void> _form(BuildContext context, WidgetRef ref, {Category? cat}) async {
    final ctl = TextEditingController(text: cat?.name ?? '');
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(cat == null ? 'Nouvelle catégorie' : 'Modifier la catégorie'),
        content: TextField(
          controller: ctl,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Nom'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, ctl.text.trim()),
              child: const Text('Enregistrer')),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    try {
      final dio = ApiService.instance.dio;
      if (cat == null) {
        await dio.post('/categories/', data: {'name': name});
      } else {
        await dio.patch('/categories/${cat.id}/', data: {'name': name});
      }
      ref.invalidate(categoriesProvider);
    } catch (e) {
      if (context.mounted) showSnack(context, parseError(e), error: true);
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Category cat) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer cette catégorie ?'),
        content: Text('« ${cat.name} » sera supprimée.'),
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
    try {
      await ApiService.instance.dio.delete('/categories/${cat.id}/');
      ref.invalidate(categoriesProvider);
    } catch (e) {
      if (context.mounted) showSnack(context, parseError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cats = ref.watch(categoriesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Administration'),
        actions: [
          IconButton(
            tooltip: 'Se déconnecter',
            onPressed: () => ref.read(authProvider.notifier).logout(),
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _form(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Ajouter une catégorie'),
      ),
      body: PageBody(
        maxWidth: 700,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
          children: [
            const Text('Catégories d’événements',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text(
                'Elles servent aux filtres et à la création des événements.',
                style: TextStyle(color: AppColors.muted)),
            const SizedBox(height: 16),
            cats.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => ErrorBox(
                message: parseError(e),
                onRetry: () => ref.invalidate(categoriesProvider),
              ),
              data: (list) => list.isEmpty
                  ? const EmptyState(
                icon: Icons.category_outlined,
                title: 'Aucune catégorie',
                message: 'Ajoutez la première catégorie.',
              )
                  : Column(
                children: [
                  for (final c in list)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: cardDecoration(),
                      child: ListTile(
                        leading: const Icon(Icons.label_outline_rounded,
                            color: AppColors.primary),
                        title: Text(c.name,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Modifier',
                              onPressed: () => _form(context, ref, cat: c),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              tooltip: 'Supprimer',
                              onPressed: () => _delete(context, ref, c),
                              icon: const Icon(Icons.delete_outline_rounded,
                                  color: AppColors.danger),
                            ),
                          ],
                        ),
                      ),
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