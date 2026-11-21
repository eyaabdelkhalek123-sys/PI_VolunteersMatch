import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_service.dart';
import '../../core/format.dart';
import '../../core/layout.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../models/event.dart';
import '../../models/registration.dart';
import '../events/event_card.dart';
import '../events/events_provider.dart';
import '../reviews/review_widgets.dart';
import '../reviews/reviews_provider.dart';
import 'event_requests_provider.dart';

/// Présences : l'association marque chaque bénévole confirmé présent ou
/// absent et valide les heures (durée de l'événement par défaut).
class AttendancePage extends ConsumerWidget {
  const AttendancePage({super.key, required this.eventId});
  final int eventId;

  void _refresh(WidgetRef ref) {
    ref.invalidate(eventRequestsProvider(eventId));
    ref.invalidate(eventDetailProvider(eventId));
  }

  Future<void> _allPresent(BuildContext context, WidgetRef ref) async {
    try {
      final n = await markAllPresent(eventId);
      _refresh(ref);
      if (context.mounted) {
        showSnack(context,
            n == 0 ? 'Rien à mettre à jour.' : '$n bénévole(s) marqué(s) présent(s).');
      }
    } catch (e) {
      if (context.mounted) showSnack(context, parseError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reqs = ref.watch(eventRequestsProvider(eventId));
    final ev = ref.watch(eventDetailProvider(eventId)).value;
    final started = ev != null && !ev.start.isAfter(DateTime.now());

    return Scaffold(
      appBar: AppBar(title: const Text('Présences')),
      body: reqs.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorBox(
          message: parseError(e),
          onRetry: () => ref.invalidate(eventRequestsProvider(eventId)),
        ),
        data: (all) {
          final list = all.where((r) => r.isConfirmed).toList();
          final present = list.where((r) => r.isPresent).length;
          final hours = list.fold<double>(0, (s, r) => s + (r.isPresent ? r.validatedHours : 0));

          return PageBody(
            maxWidth: 760,
            child: RefreshIndicator(
              onRefresh: () async {
                _refresh(ref);
                await ref.read(eventRequestsProvider(eventId).future);
              },
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (ev != null) _Header(ev, present, list.length, hours),
                  const SizedBox(height: 12),
                  if (ev != null && !started)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.info_outline_rounded,
                              color: Color(0xFFB45309)),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'La présence s’enregistre à partir du début '
                                  'de l’événement.',
                              style: TextStyle(color: Color(0xFFB45309)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (ev != null && started && list.isNotEmpty) ...[
                    OutlinedButton.icon(
                      onPressed: () => _allPresent(context, ref),
                      icon: const Icon(Icons.done_all_rounded),
                      label: const Text('Tout marquer présent'),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (list.isEmpty)
                    const EmptyState(
                      icon: Icons.group_off_outlined,
                      title: 'Aucun bénévole confirmé',
                      message:
                      'Seuls les bénévoles confirmés apparaissent ici.',
                    ),
                  for (final r in list)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _AttendanceCard(
                        key: ValueKey(r.id),
                        request: r,
                        event: ev,
                        enabled: started,
                        onChanged: () => _refresh(ref),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.event, this.present, this.total, this.hours);
  final EventItem event;
  final int present, total;
  final double hours;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: cardDecoration(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(event.title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(fmtRange(event.start, event.end),
            style: const TextStyle(color: AppColors.muted, fontSize: 13)),
        const SizedBox(height: 8),
        Text(
          '$present / $total présent(s) · ${fmtDuration(hours)} validées '
              '(durée de l’événement : ${fmtDuration(event.durationHours)})',
          style: const TextStyle(
              color: AppColors.primary, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}

class _AttendanceCard extends ConsumerStatefulWidget {
  const _AttendanceCard({
    super.key,
    required this.request,
    required this.event,
    required this.enabled,
    required this.onChanged,
  });
  final RegistrationRequest request;
  final EventItem? event;
  final bool enabled;
  final VoidCallback onChanged;

  @override
  ConsumerState<_AttendanceCard> createState() => _AttendanceCardState();
}

class _AttendanceCardState extends ConsumerState<_AttendanceCard> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      widget.onChanged();
    } catch (e) {
      if (mounted) showSnack(context, parseError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editHours() async {
    final max = widget.event?.durationHours ?? 24;
    final ctl = TextEditingController(
        text: widget.request.validatedHours
            .toString()
            .replaceAll(RegExp(r'\.0$'), ''));
    final value = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Heures validées'),
        content: TextField(
          controller: ctl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
              helperText: 'Maximum : ${fmtDuration(max)} (durée de l’événement)'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler')),
          TextButton(
            onPressed: () => Navigator.pop(
                ctx, double.tryParse(ctl.text.trim().replaceAll(',', '.'))),
            child: const Text('Valider'),
          ),
        ],
      ),
    );
    ctl.dispose();
    if (value == null) return;
    await _run(() async {
      await markAttendance(widget.request.id, 'present', hours: value);
    });
  }

  Future<void> _rate() async {
    final r = widget.request;
    final ev = widget.event;
    if (ev == null) return;
    final input = await showReviewDialog(context, targetName: r.participant.name);
    if (input == null) return;
    await _run(() async {
      await createReview(
          eventId: ev.id,
          targetId: r.participant.id,
          rating: input.rating,
          comment: input.comment);
      ref.invalidate(pendingReviewsProvider);
      ref.invalidate(givenReviewsProvider);
      if (mounted) showSnack(context, 'Avis envoyé.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    final p = r.participant;
    final color = attendanceColor(r.attendance);
    final can = widget.enabled && !_busy;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(30),
                onTap: () => context.push('/user/${p.id}'),
                child: CircleAvatar(
                  radius: 22,
                  backgroundColor: const Color(0xFFCCFBF1),
                  child: Text(p.initials,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDark)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                    if (p.city.isNotEmpty)
                      Text(p.city,
                          style: const TextStyle(
                              color: AppColors.muted, fontSize: 13)),
                  ],
                ),
              ),
              Pill(
                  r.isPresent
                      ? 'Présent · ${fmtDuration(r.validatedHours)}'
                      : (r.attendance == 'absent' ? 'Absent' : 'À renseigner'),
                  color),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                    backgroundColor: r.isPresent
                        ? attendanceColor('present')
                        : AppColors.primary,
                  ),
                  onPressed: can
                      ? () => _run(() async {
                    await markAttendance(r.id, 'present');
                  })
                      : null,
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Présent'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                    foregroundColor: AppColors.danger,
                    backgroundColor: r.attendance == 'absent'
                        ? const Color(0xFFFEF2F2)
                        : null,
                  ),
                  onPressed: can
                      ? () => _run(() async {
                    await markAttendance(r.id, 'absent');
                  })
                      : null,
                  icon: const Icon(Icons.close_rounded),
                  label: const Text('Absent'),
                ),
              ),
              if (r.isPresent) ...[
                const SizedBox(width: 6),
                IconButton(
                  tooltip: 'Modifier les heures',
                  onPressed: can ? _editHours : null,
                  icon: const Icon(Icons.timer_outlined),
                ),
              ],
            ],
          ),
          if (r.isPresent && !r.hasReviewed) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _busy ? null : _rate,
                icon: const Icon(Icons.star_outline_rounded),
                label: const Text('Noter ce bénévole'),
              ),
            ),
          ],
          if (r.isPresent && r.hasReviewed)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Pill('Avis envoyé', AppColors.primary),
            ),
        ],
      ),
    );
  }
}
