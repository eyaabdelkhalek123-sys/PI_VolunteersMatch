import 'package:flutter/material.dart';

const _months = [
  'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin',
  'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'
];
const _days = ['lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.', 'dim.'];

String _two(int n) => n.toString().padLeft(2, '0');

String fmtDate(DateTime d) =>
    '${_days[d.weekday - 1]} ${d.day} ${_months[d.month - 1]} ${d.year}';
String fmtTime(DateTime d) => '${_two(d.hour)}h${_two(d.minute)}';
String fmtDateTime(DateTime d) => '${fmtDate(d)} à ${fmtTime(d)}';

String fmtRange(DateTime s, DateTime e) {
  final same = s.year == e.year && s.month == e.month && s.day == e.day;
  return same
      ? '${fmtDate(s)} · ${fmtTime(s)} – ${fmtTime(e)}'
      : '${fmtDateTime(s)} → ${fmtDateTime(e)}';
}

String fmtDuration(double h) =>
    h == h.roundToDouble() ? '${h.toInt()} h' : '${h.toStringAsFixed(1)} h';

String isoDate(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

/// Choisit une date puis une heure.
Future<DateTime?> pickDateTime(BuildContext context, {DateTime? initial}) async {
  final base = initial ?? DateTime.now().add(const Duration(days: 1));
  final date = await showDatePicker(
    context: context,
    initialDate: base,
    firstDate: DateTime(2020),
    lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
  );
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(base),
  );
  if (time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}