import 'package:flutter/material.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../models/event.dart';

class Pill extends StatelessWidget {
  const Pill(this.text, this.color, {super.key});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color.withAlpha(28),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(text,
        style: TextStyle(
            color: color, fontSize: 12, fontWeight: FontWeight.w700)),
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Row(
      children: [
        Icon(icon, size: 16, color: AppColors.muted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text,
              style:
              const TextStyle(color: AppColors.muted, fontSize: 13)),
        ),
      ],
    ),
  );
}

class EventCard extends StatelessWidget {
  const EventCard(
      {super.key, required this.event, required this.onTap, this.trailing});

  final EventItem event;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final e = event;
    final Widget status = e.cancelled
        ? const Pill('Annulé', AppColors.danger)
        : e.full
        ? const Pill('Complet', Color(0xFFB45309))
        : Pill('${e.placesLeft} place${e.placesLeft > 1 ? 's' : ''}',
        AppColors.primary);

    return Container(
      decoration: cardDecoration(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Pill(e.categoryName, const Color(0xFF2563EB)),
                    const SizedBox(width: 8),
                    status,
                    const Spacer(),
                    if (trailing != null) trailing!,
                  ],
                ),
                const SizedBox(height: 12),
                Text(e.title,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(e.associationName,
                    style:
                    const TextStyle(color: AppColors.primary, fontSize: 13)),
                const SizedBox(height: 6),
                _InfoRow(Icons.event_rounded, fmtRange(e.start, e.end)),
                _InfoRow(
                  Icons.location_on_outlined,
                  e.location.isEmpty ? e.city : '${e.location} · ${e.city}',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}