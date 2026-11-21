import 'package:flutter/material.dart';
import 'event.dart';

String registrationLabel(String status) => switch (status) {
  'confirmed' => 'Confirmée',
  'pending' => 'En attente de validation',
  'waitlist' => 'Liste d’attente',
  'rejected' => 'Refusée',
  'cancelled' => 'Annulée',
  _ => status,
};

/// Texte d'un statut ; en liste d'attente on ajoute le rang (« · n°2 »).
String registrationText(String status, int? rank) =>
    status == 'waitlist' && rank != null
        ? '${registrationLabel(status)} · n°$rank'
        : registrationLabel(status);

Color registrationColor(String status) => switch (status) {
  'confirmed' => const Color(0xFF16A34A),
  'pending' => const Color(0xFFB45309),
  'waitlist' => const Color(0xFF2563EB),
  'rejected' => const Color(0xFFDC2626),
  _ => const Color(0xFF64748B),
};

String attendanceLabel(String a) => switch (a) {
  'present' => 'Présent',
  'absent' => 'Absent',
  _ => 'Présence non renseignée',
};

Color attendanceColor(String a) => switch (a) {
  'present' => const Color(0xFF16A34A),
  'absent' => const Color(0xFFDC2626),
  _ => const Color(0xFF64748B),
};

/// Inscription vue par le bénévole (avec l'événement).
class Registration {
  final int id;
  final String status;
  final String decisionReason;
  final int? waitlistRank;
  final EventItem event;
  final DateTime createdAt;
  final String attendance;
  final double validatedHours;
  final bool hasReviewed;

  const Registration({
    required this.id,
    required this.status,
    required this.decisionReason,
    required this.event,
    required this.createdAt,
    this.waitlistRank,
    this.attendance = 'unknown',
    this.validatedHours = 0,
    this.hasReviewed = false,
  });

  factory Registration.fromJson(dynamic j) => Registration(
    id: j['id'],
    status: j['status'] ?? 'pending',
    decisionReason: j['decision_reason'] ?? '',
    waitlistRank: j['waitlist_rank'],
    event: EventItem.fromJson(j['event']),
    createdAt: DateTime.parse(j['created_at']).toLocal(),
    attendance: j['attendance'] ?? 'unknown',
    validatedHours: (j['validated_hours'] as num?)?.toDouble() ?? 0,
    hasReviewed: j['has_reviewed'] ?? false,
  );

  bool get isPresent => attendance == 'present';
}

/// Bénévole tel que vu par l'association (pas d'e-mail ni de téléphone).
class RegistrationParticipant {
  final int id;
  final String name, city, skills;

  const RegistrationParticipant({
    required this.id,
    required this.name,
    required this.city,
    required this.skills,
  });

  factory RegistrationParticipant.fromJson(dynamic j) =>
      RegistrationParticipant(
        id: j['id'],
        name: j['name'] ?? '',
        city: j['city'] ?? '',
        skills: j['skills'] ?? '',
      );

  String get initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    final s = parts.length > 1 ? '${parts[0][0]}${parts[1][0]}' : parts[0][0];
    return s.toUpperCase();
  }
}

/// Demande d'inscription vue par l'association propriétaire de l'événement.
class RegistrationRequest {
  final int id;
  final String status;
  final String decisionReason;
  final int? waitlistRank;
  final DateTime createdAt;
  final RegistrationParticipant participant;
  final String attendance;
  final double validatedHours;
  final bool hasReviewed;

  const RegistrationRequest({
    required this.id,
    required this.status,
    required this.decisionReason,
    required this.createdAt,
    required this.participant,
    this.waitlistRank,
    this.attendance = 'unknown',
    this.validatedHours = 0,
    this.hasReviewed = false,
  });

  factory RegistrationRequest.fromJson(dynamic j) => RegistrationRequest(
    id: j['id'],
    status: j['status'] ?? 'pending',
    decisionReason: j['decision_reason'] ?? '',
    waitlistRank: j['waitlist_rank'],
    createdAt: DateTime.parse(j['created_at']).toLocal(),
    participant: RegistrationParticipant.fromJson(j['participant']),
    attendance: j['attendance'] ?? 'unknown',
    validatedHours: (j['validated_hours'] as num?)?.toDouble() ?? 0,
    hasReviewed: j['has_reviewed'] ?? false,
  );

  bool get isPending => status == 'pending';
  bool get isConfirmed => status == 'confirmed';
  bool get isPresent => attendance == 'present';
  bool get isWaitlist => status == 'waitlist';
}