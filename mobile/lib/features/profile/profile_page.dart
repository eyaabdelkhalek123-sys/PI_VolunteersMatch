import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/format.dart';
import '../../core/layout.dart';
import '../../core/rating.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../models/user.dart';
import '../auth/auth_provider.dart';
import '../events/event_card.dart';

/// Mon profil : identité, note moyenne, heures (bénévole) et raccourcis.
class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  @override
  void initState() {
    super.initState();
    // Recharge la note moyenne et le total d'heures
    Future.microtask(() async {
      try {
        await ref.read(authProvider.notifier).refresh();
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    if (user == null) return const SizedBox.shrink();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mon profil'),
        actions: [
          IconButton(
            tooltip: 'Modifier le profil',
            onPressed: () => context.push('/profile/edit'),
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
      body: PageBody(
        maxWidth: 700,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _Header(user: user),
            const SizedBox(height: 16),
            if (user.isParticipant)
              Row(
                children: [
                  Expanded(
                    child: StatCard(
                        icon: Icons.schedule_rounded,
                        value: fmtDuration(user.totalHours),
                        label: 'Heures de bénévolat',
                        color: AppColors.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatCard(
                        icon: Icons.star_rounded,
                        value: user.ratingAvg == null
                            ? '—'
                            : user.ratingAvg!
                            .toStringAsFixed(1)
                            .replaceAll('.', ','),
                        label: '${user.ratingCount} avis reçus',
                        color: AppColors.accent),
                  ),
                ],
              ),
            if (user.isParticipant) const SizedBox(height: 16),
            _InfoCard(user: user),
            const SizedBox(height: 16),
            Container(
              decoration: cardDecoration(),
              child: Column(
                children: [
                  _Tile(Icons.edit_outlined, 'Modifier mon profil',
                      () => context.push('/profile/edit')),
                  if (user.isParticipant)
                    _Tile(Icons.history_rounded,
                        'Mon historique et mes attestations',
                            () => context.push('/my-registrations')),
                  if (!user.isAdmin)
                    _Tile(Icons.star_outline_rounded, 'Mes avis',
                            () => context.push('/reviews')),
                  _Tile(Icons.notifications_none_rounded, 'Notifications',
                          () => context.push('/notifications')),
                  if (user.isAssociation && user.isApproved)
                    _Tile(Icons.visibility_outlined, 'Voir mon profil public',
                            () => context.push('/org/${user.id}')),
                  if (user.isParticipant)
                    _Tile(Icons.visibility_outlined, 'Voir mon profil public',
                            () => context.push('/user/${user.id}')),
                ],
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => ref.read(authProvider.notifier).logout(),
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Se déconnecter'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.user});
  final AppUser user;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      gradient: headerGradient,
      borderRadius: BorderRadius.circular(24),
    ),
    child: Column(
      children: [
        UserAvatar(user: user, radius: 42, onDark: true),
        const SizedBox(height: 14),
        Text(user.displayName,
            textAlign: TextAlign.center,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Pill(user.roleLabel, Colors.white),
        if (!user.isAdmin) ...[
          const SizedBox(height: 10),
          RatingSummaryRow(
              avg: user.ratingAvg, count: user.ratingCount, onDark: true),
        ],
      ],
    ),
  );
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.user});
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final rows = <(IconData, String, String)>[
      (Icons.mail_outline_rounded, 'E-mail', user.email),
      (Icons.phone_outlined, 'Téléphone', user.phone),
      (Icons.location_on_outlined, 'Ville', user.city),
      if (user.isParticipant) ...[
        (Icons.cake_outlined, 'Date de naissance', user.birthDate),
        (Icons.psychology_outlined, 'Compétences', user.skills),
      ],
      if (user.isAssociation) ...[
        (Icons.place_outlined, 'Adresse', user.address),
        (Icons.badge_outlined, 'N° d’enregistrement', user.registrationNumber),
        (Icons.category_outlined, 'Domaines d’action', user.domains),
        (Icons.link_rounded, 'Site web', user.website),
        (Icons.notes_rounded, 'Description', user.description),
      ],
    ].where((r) => r.$3.trim().isNotEmpty).toList();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: cardDecoration(),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++)
            Padding(
              padding: EdgeInsets.only(bottom: i == rows.length - 1 ? 0 : 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(rows[i].$1, size: 20, color: AppColors.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(rows[i].$2,
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.muted)),
                        Text(rows[i].$3,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.icon, this.label, this.onTap);
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon, color: AppColors.primary),
    title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
    trailing: const Icon(Icons.chevron_right_rounded),
    onTap: onTap,
  );
}
