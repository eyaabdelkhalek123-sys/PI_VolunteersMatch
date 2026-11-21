import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_service.dart';
import '../../core/format.dart';
import '../../core/layout.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../models/event.dart';
import '../../models/registration.dart';
import '../events/event_card.dart';
import '../events/events_provider.dart';
import 'event_requests_provider.dart';

/// Ordre d'affichage des sections et leur titre.
const _order = ['pending', 'confirmed', 'waitlist', 'rejected'];
const _titles = {
  'pending': 'À valider',
  'confirmed': 'Confirmés',
  'waitlist': 'Liste d’attente',
  'rejected': 'Refusés',
};

class EventRequestsPage extends ConsumerWidget {
  const EventRequestsPage({super.key, required this.eventId});
  final int eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(eventRequestsProvider(eventId));
    final eventAsync = ref.watch(eventDetailProvider(eventId));

    // Places réellement libres (capacité - pending - confirmées).
    // null tant que l'événement n'est pas chargé.
    int? freeSeats;
    final ev = eventAsync.value;
    if (ev != null) {
      final left = ev.capacity - ev.registeredCount;
      freeSeats = left < 0 ? 0 : left;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Demandes d’inscription')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorBox(
          message: parseError(e),
          onRetry: () => ref.invalidate(eventRequestsProvider(eventId)),
        ),
        data: (list) => PageBody(
          maxWidth: 760,
          child: RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(eventRequestsProvider(eventId));
              ref.invalidate(eventDetailProvider(eventId));
              await ref.read(eventRequestsProvider(eventId).future);
            },
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (ev != null) _EventHeader(ev),
                const SizedBox(height: 16),
                if (list.isEmpty)
                  const EmptyState(
                    icon: Icons.inbox_outlined,
                    title: 'Aucune demande pour le moment',
                    message:
                    'Les inscriptions à votre événement apparaîtront ici.',
                  ),
                for (final status in _order)
                  ..._section(
                      status, list.where((r) => r.status == status), freeSeats),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _section(
      String status, Iterable<RegistrationRequest> items, int? freeSeats) {
    final list = items.toList();
    if (list.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 10),
        child: Text(
          '${_titles[status]} (${list.length})',
          style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.text),
        ),
      ),
      if (status == 'waitlist') _WaitlistHint(freeSeats: freeSeats),
      for (var i = 0; i < list.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _RequestCard(
            key: ValueKey(list[i].id),
            eventId: eventId,
            request: list[i],
            canPromote: freeSeats == null || freeSeats > 0,
            isFirst: i == 0,
            isLast: i == list.length - 1,
          ),
        ),
    ];
  }
}

class _EventHeader extends StatelessWidget {
  const _EventHeader(this.event);
  final EventItem event;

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
          '${event.registeredCount} / ${event.capacity} places occupées',
          style: const TextStyle(
              color: AppColors.primary, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}

/// Bandeau au-dessus de la liste d'attente : dit s'il reste une place libre.
class _WaitlistHint extends StatelessWidget {
  const _WaitlistHint({required this.freeSeats});
  final int? freeSeats;

  @override
  Widget build(BuildContext context) {
    final free = freeSeats;
    if (free == null) return const SizedBox.shrink();
    final ok = free > 0;
    final color = ok ? AppColors.primary : const Color(0xFFB45309);
    final text = ok
        ? '$free place${free > 1 ? 's' : ''} libre${free > 1 ? 's' : ''} : '
        'vous pouvez promouvoir un bénévole de la liste d’attente.'
        : 'Aucune place libre. Augmentez le nombre de places (Modifier) '
        'ou attendez une désinscription pour promouvoir un bénévole.';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withAlpha(28),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ok ? Icons.event_seat_rounded : Icons.info_outline_rounded,
              color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: TextStyle(color: color, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

class _RequestCard extends ConsumerStatefulWidget {
  const _RequestCard({
    super.key,
    required this.eventId,
    required this.request,
    required this.canPromote,
    required this.isFirst,
    required this.isLast,
  });
  final int eventId;
  final RegistrationRequest request;
  final bool canPromote; // une place est libre
  final bool isFirst, isLast; // position dans la liste d'attente

  @override
  ConsumerState<_RequestCard> createState() => _RequestCardState();
}

class _RequestCardState extends ConsumerState<_RequestCard> {
  bool _busy = false;

  void _refresh() {
    ref.invalidate(eventRequestsProvider(widget.eventId));
    ref.invalidate(eventDetailProvider(widget.eventId));
    ref.invalidate(myEventsProvider);
    ref.invalidate(eventsProvider);
  }

  /// Exécute l'action, affiche le message (si fourni) puis rafraîchit.
  Future<void> _run(Future<void> Function() action, String? success) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      if (success != null) showSnack(context, success);
      _refresh();
    } catch (e) {
      if (!mounted) return;
      showSnack(context, parseError(e), error: true);
      _refresh(); // la demande a peut-être déjà été traitée
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _accept() {
    final r = widget.request;
    return _run(() async {
      await acceptRequest(r.id);
    }, '${r.participant.name} est confirmé(e).');
  }

  Future<void> _reject() async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _RejectDialog(),
    );
    if (reason == null || !mounted) return; // « Retour »
    final r = widget.request;
    await _run(() async {
      await rejectRequest(r.id, reason: reason);
    }, 'La demande de ${r.participant.name} a été refusée.');
  }

  Future<void> _promote() {
    final r = widget.request;
    return _run(() async {
      await promoteRequest(r.id);
    }, '${r.participant.name} est promu(e) : inscription confirmée.');
  }

  Future<void> _move(String direction) {
    final r = widget.request;
    return _run(() async {
      await moveInWaitlist(r.id, direction);
    }, null);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    final p = r.participant;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: const Color(0xFFCCFBF1),
                child: Text(p.initials,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark)),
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
                    if (r.isWaitlist && r.waitlistRank != null) ...[
                      const SizedBox(height: 4),
                      Pill('Rang n°${r.waitlistRank}',
                          registrationColor('waitlist')),
                    ],
                  ],
                ),
              ),
              if (r.isWaitlist) ...[
                IconButton(
                  tooltip: 'Monter dans la liste',
                  visualDensity: VisualDensity.compact,
                  onPressed:
                  (_busy || widget.isFirst) ? null : () => _move('up'),
                  icon: const Icon(Icons.arrow_upward_rounded),
                ),
                IconButton(
                  tooltip: 'Descendre dans la liste',
                  visualDensity: VisualDensity.compact,
                  onPressed:
                  (_busy || widget.isLast) ? null : () => _move('down'),
                  icon: const Icon(Icons.arrow_downward_rounded),
                ),
              ],
            ],
          ),
          if (p.skills.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Compétences : ${p.skills}',
                style: const TextStyle(color: AppColors.muted, fontSize: 13)),
          ],
          const SizedBox(height: 6),
          Text('Demande du ${fmtDateTime(r.createdAt)}',
              style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          if (r.status == 'rejected' && r.decisionReason.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('Motif : ${r.decisionReason}',
                style: TextStyle(
                    color: registrationColor('rejected'), fontSize: 13)),
          ],
          if (r.isPending) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy ? null : _reject,
                    style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.danger),
                    child: const Text('Refuser'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _busy ? null : _accept,
                    child: _busy
                        ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                        : const Text('Accepter'),
                  ),
                ),
              ],
            ),
          ],
          if (r.isWaitlist) ...[
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: (_busy || !widget.canPromote) ? null : _promote,
              icon: _busy
                  ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.how_to_reg_rounded),
              label: const Text('Promouvoir (confirmer)'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Boîte de dialogue de refus : renvoie le motif (peut être vide),
/// ou null si l'association clique sur « Retour ».
class _RejectDialog extends StatefulWidget {
  const _RejectDialog();

  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Refuser cette demande ?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
              'Le bénévole verra le refus dans « Mes inscriptions ». '
                  'Vous pouvez indiquer un motif (facultatif).'),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            maxLength: 255,
            maxLines: 3,
            decoration: const InputDecoration(hintText: 'Motif du refus'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Retour'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child:
          const Text('Refuser', style: TextStyle(color: AppColors.danger)),
        ),
      ],
    );
  }
}