import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_service.dart';
import '../../core/widgets.dart';
import '../../models/event.dart';
import '../../models/registration.dart';
import '../events/events_provider.dart';
import 'registrations_provider.dart';

class RegistrationActions extends ConsumerStatefulWidget {
  const RegistrationActions({super.key, required this.event});
  final EventItem event;

  @override
  ConsumerState<RegistrationActions> createState() =>
      _RegistrationActionsState();
}

class _RegistrationActionsState extends ConsumerState<RegistrationActions> {
  bool _busy = false;

  /// Exécute une action, affiche le message, puis rafraîchit les données.
  Future<void> _run(Future<String> Function() action) async {
    setState(() => _busy = true);
    try {
      final message = await action();
      if (!mounted) return;
      showSnack(context, message);
      ref.invalidate(eventDetailProvider(widget.event.id));
      ref.invalidate(eventsProvider);
      ref.invalidate(myRegistrationsProvider);
    } catch (e) {
      if (mounted) showSnack(context, parseError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _register() => _run(() async {
    final r = await registerToEvent(widget.event.id);
    return switch (r.status) {
      'confirmed' => 'Inscription confirmée !',
      'pending' =>
      'Demande envoyée : en attente de validation par l’association.',
      _ => r.waitlistRank == null
          ? 'Vous êtes sur la liste d’attente.'
          : 'Vous êtes sur la liste d’attente (n°${r.waitlistRank}).',
    };
  });

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Annuler cette inscription ?'),
        content: const Text('Votre place sera libérée.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Non')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Oui, annuler')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(() async {
      await cancelRegistration(widget.event.myRegistrationId!);
      return 'Inscription annulée.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.event;
    final status = e.myRegistrationStatus;

    // Pas encore inscrit : bouton d'inscription
    if (status == null) {
      return FilledButton(
        onPressed: _busy ? null : _register,
        child: _busy
            ? const SizedBox(
            height: 20,
            width: 20,
            child: CircularProgressIndicator(
                strokeWidth: 2, color: Colors.white))
            : Text(e.full ? 'Rejoindre la liste d’attente' : 'S’inscrire'),
      );
    }

    // Déjà inscrit : statut + bouton d'annulation
    final color = registrationColor(status);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: color.withAlpha(28),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(Icons.info_outline_rounded, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Votre inscription : '
                          '${registrationText(status, e.myWaitlistRank)}',
                      style: TextStyle(
                          color: color, fontWeight: FontWeight.w700),
                    ),
                    if (status == 'rejected' &&
                        (e.myRegistrationReason ?? '').isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text('Motif : ${e.myRegistrationReason}',
                          style: TextStyle(color: color)),
                    ],
                    if (status == 'waitlist') ...[
                      const SizedBox(height: 4),
                      Text(
                          'Si une place se libère, l’association pourra '
                              'confirmer votre inscription.',
                          style: TextStyle(color: color, fontSize: 13)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (status != 'rejected') ...[
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _busy ? null : _cancel,
            child: Text(status == 'waitlist'
                ? 'Quitter la liste d’attente'
                : 'Se désinscrire'),
          ),
        ],
      ],
    );
  }
}