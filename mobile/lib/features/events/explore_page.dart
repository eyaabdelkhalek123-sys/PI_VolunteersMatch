import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_service.dart';
import '../../core/format.dart';
import '../../core/layout.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../auth/auth_provider.dart';
import '../notifications/notification_bell.dart';
import 'event_card.dart';
import 'events_provider.dart';

class ExplorePage extends ConsumerStatefulWidget {
  const ExplorePage({super.key, required this.visitor});
  final bool visitor;

  @override
  ConsumerState<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends ConsumerState<ExplorePage> {
  final _search = TextEditingController();
  final _city = TextEditingController();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    Future.microtask(() =>
        ref.read(filtersProvider.notifier).update(const EventFilters()));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _search.dispose();
    _city.dispose();
    super.dispose();
  }

  void _debounced(VoidCallback fn) {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 400), fn);
  }

  void _update(EventFilters f) => ref.read(filtersProvider.notifier).update(f);

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
    );
    if (d != null) _update(ref.read(filtersProvider).copyWith(date: d));
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: const Color(0xFFCCFBF1),
      backgroundColor: Colors.white,
      side: const BorderSide(color: AppColors.border),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final filters = ref.watch(filtersProvider);
    final events = ref.watch(eventsProvider);
    final cats = ref.watch(categoriesProvider);
    final user = ref.watch(authProvider).user;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.volunteer_activism_rounded, color: AppColors.primary),
            SizedBox(width: 8),
            Flexible(
              child: Text('VolunteersMatch',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        ),
        actions: widget.visitor
            ? [
          TextButton(
              onPressed: () => context.go('/login'),
              child: const Text('Connexion')),
          Padding(
            padding: const EdgeInsets.only(left: 4, right: 12),
            child: FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              onPressed: () => context.go('/register'),
              child: const Text('Inscription'),
            ),
          ),
        ]
            : [
          IconButton(
            tooltip: 'Mes inscriptions',
            onPressed: () => context.push('/my-registrations'),
            icon: const Icon(Icons.event_available_rounded),
          ),
          const NotificationBell(),
          IconButton(
            tooltip: 'Mon profil',
            onPressed: () => context.push('/profile'),
            icon: const Icon(Icons.account_circle_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          // ---------- Bandeau + recherche ----------
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(gradient: headerGradient),
            child: PageBody(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.visitor
                          ? 'Trouvez votre prochaine mission'
                          : 'Bonjour ${user?.firstName ?? ''} 👋',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Collectes, plantations, nettoyages, soutien scolaire…',
                      style: TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _search,
                      onChanged: (v) => _debounced(() =>
                          _update(ref.read(filtersProvider).copyWith(search: v))),
                      decoration: InputDecoration(
                        hintText: 'Rechercher un événement…',
                        prefixIcon: const Icon(Icons.search_rounded),
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none),
                        enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none),
                        focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // ---------- Filtres + résultats ----------
          Expanded(
            child: PageBody(
              child: RefreshIndicator(
                onRefresh: () async {
                  ref.invalidate(eventsProvider);
                  await ref.read(eventsProvider.future);
                },
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                  children: [
                    SizedBox(
                      height: 42,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          _chip('Toutes', filters.categoryId == null,
                                  () => _update(filters.copyWith(clearCategory: true))),
                          ...cats.maybeWhen(
                            data: (list) => list
                                .map((c) => _chip(
                                c.name,
                                filters.categoryId == c.id,
                                    () => _update(
                                    filters.copyWith(categoryId: c.id))))
                                .toList(),
                            orElse: () => <Widget>[],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _city,
                            onChanged: (v) => _debounced(() => _update(
                                ref.read(filtersProvider).copyWith(city: v))),
                            decoration: const InputDecoration(
                              hintText: 'Ville',
                              prefixIcon: Icon(Icons.location_on_outlined),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 54)),
                          onPressed: _pickDate,
                          icon: const Icon(Icons.calendar_month_outlined),
                          label: Text(filters.date == null
                              ? 'Date'
                              : 'Dès le ${filters.date!.day}/${filters.date!.month}'),
                        ),
                      ],
                    ),
                    if (!filters.isEmpty)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () {
                            _search.clear();
                            _city.clear();
                            _update(const EventFilters());
                          },
                          icon: const Icon(Icons.close_rounded, size: 18),
                          label: const Text('Réinitialiser les filtres'),
                        ),
                      ),
                    const SizedBox(height: 8),
                    events.when(
                      loading: () => const Padding(
                        padding: EdgeInsets.all(40),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                      error: (e, _) => ErrorBox(
                        message: parseError(e),
                        onRetry: () => ref.invalidate(eventsProvider),
                      ),
                      data: (list) => list.isEmpty
                          ? EmptyState(
                        icon: Icons.event_busy_rounded,
                        title: 'Aucun événement trouvé',
                        message: filters.isEmpty
                            ? 'Aucune mission à venir pour le moment.'
                            : 'Essayez de modifier vos filtres.',
                      )
                          : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding:
                            const EdgeInsets.only(bottom: 12, top: 4),
                            child: Text(
                              '${list.length} événement${list.length > 1 ? 's' : ''}',
                              style: const TextStyle(
                                  color: AppColors.muted,
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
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
                    const SizedBox(height: 12),
                    Container(
                      decoration: cardDecoration(),
                      child: ListTile(
                        leading: const Icon(Icons.mail_outline_rounded,
                            color: AppColors.primary),
                        title: const Text('Une question ?',
                            style: TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: const Text("Contactez l'équipe"),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => context.push('/contact'),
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