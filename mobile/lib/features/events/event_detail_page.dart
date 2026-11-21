import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_service.dart';
import '../../core/format.dart';
import '../../core/layout.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../models/event.dart';
import '../auth/auth_provider.dart';
import 'event_card.dart';
import 'events_provider.dart';
import '../participant/registration_actions.dart';

class EventDetailPage extends ConsumerWidget {
  const EventDetailPage({super.key, required this.eventId});
  final int eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(eventDetailProvider(eventId));
    final user = ref.watch(authProvider).user;

    return Scaffold(
      appBar: AppBar(title: const Text('Détail de l’événement')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorBox(
          message: parseError(e),
          onRetry: () => ref.invalidate(eventDetailProvider(eventId)),
        ),
        data: (e) => PageBody(
          maxWidth: 760,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              _hero(context, e),
              if (e.cancelled) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.cancel_outlined, color: AppColors.danger),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text('Cet événement a été annulé.',
                            style: TextStyle(color: AppColors.danger)),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: cardDecoration(),
                child: Column(
                  children: [
                    _Info(Icons.event_rounded, 'Date', fmtRange(e.start, e.end)),
                    _Info(Icons.timer_outlined, 'Durée estimée',
                        fmtDuration(e.durationHours)),
                    _Info(Icons.location_on_outlined, 'Lieu',
                        e.location.isEmpty ? e.city : '${e.location}, ${e.city}'),
                    _Info(Icons.groups_rounded, 'Places restantes',
                        '${e.placesLeft} sur ${e.capacity}'),
                    _Info(
                        Icons.verified_user_outlined,
                        'Inscription',
                        e.autoConfirm
                            ? 'Confirmée automatiquement'
                            : 'Soumise à validation de l’association',
                        last: true),
                  ],
                ),
              ),
              if (e.description.trim().isNotEmpty) ...[
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: cardDecoration(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Description',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 16)),
                      const SizedBox(height: 8),
                      Text(e.description, style: const TextStyle(height: 1.5)),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              if (!e.cancelled && user == null)
                FilledButton(
                  onPressed: () => context.go('/login'),
                  child: const Text('Se connecter pour participer'),
                ),
              if (!e.cancelled && user != null && user.role == 'participant')
                RegistrationActions(event: e),
              if (user != null &&
                  user.isAssociation &&
                  user.id == e.associationId) ...[
                OutlinedButton.icon(
                  onPressed: () =>
                      context.push('/manage/registrations/${e.id}'),
                  icon: const Icon(Icons.how_to_reg_rounded),
                  label: const Text('Gérer les inscriptions'),
                ),
                if (!e.cancelled && !e.start.isAfter(DateTime.now())) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () =>
                        context.push('/manage/attendance/${e.id}'),
                    icon: const Icon(Icons.fact_check_outlined),
                    label: const Text('Enregistrer les présences'),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _hero(BuildContext context, EventItem e) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      gradient: headerGradient,
      borderRadius: BorderRadius.circular(24),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Pill(e.categoryName, Colors.white),
        const SizedBox(height: 14),
        Text(e.title,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        InkWell(
          onTap: () => context.push('/org/${e.associationId}'),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.apartment_rounded,
                  color: Colors.white70, size: 18),
              const SizedBox(width: 6),
              Flexible(
                child: Text(e.associationName,
                    style: const TextStyle(
                        color: Colors.white,
                        decoration: TextDecoration.underline,
                        decorationColor: Colors.white70)),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Info extends StatelessWidget {
  const _Info(this.icon, this.label, this.value, {this.last = false});
  final IconData icon;
  final String label, value;
  final bool last;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: last ? 0 : 14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
              color: const Color(0xFFF0FDFA),
              borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, size: 20, color: AppColors.primary),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.muted)),
              const SizedBox(height: 2),
              Text(value,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 15)),
            ],
          ),
        ),
      ],
    ),
  );
}