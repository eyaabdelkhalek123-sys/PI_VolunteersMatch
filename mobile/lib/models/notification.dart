import 'package:flutter/material.dart';

class AppNotification {
  final int id;
  final String kind, title, message;
  final int? eventId;
  final bool isRead;
  final DateTime createdAt;

  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.message,
    required this.eventId,
    required this.isRead,
    required this.createdAt,
  });

  factory AppNotification.fromJson(dynamic j) => AppNotification(
    id: j['id'],
    kind: j['kind'] ?? '',
    title: j['title'] ?? '',
    message: j['message'] ?? '',
    eventId: j['event_id'],
    isRead: j['is_read'] ?? false,
    createdAt: DateTime.parse(j['created_at']).toLocal(),
  );

  IconData get icon => switch (kind) {
    'confirmed' || 'promoted' => Icons.check_circle_outline_rounded,
    'rejected' => Icons.cancel_outlined,
    'waitlist' => Icons.hourglass_top_rounded,
    'seat_free' => Icons.event_seat_rounded,
    'reminder' => Icons.alarm_rounded,
    'event_changed' => Icons.edit_calendar_rounded,
    'event_cancelled' => Icons.event_busy_rounded,
    'new_request' => Icons.person_add_alt_1_rounded,
    'unregistered' => Icons.person_remove_alt_1_rounded,
    'account' => Icons.verified_user_outlined,
    'review' => Icons.star_outline_rounded,
    _ => Icons.notifications_none_rounded,
  };

  Color get color => switch (kind) {
    'confirmed' || 'promoted' => const Color(0xFF16A34A),
    'rejected' || 'event_cancelled' || 'unregistered' =>
    const Color(0xFFDC2626),
    'waitlist' || 'seat_free' => const Color(0xFF2563EB),
    'reminder' || 'event_changed' => const Color(0xFFB45309),
    _ => const Color(0xFF0F766E),
  };
}
