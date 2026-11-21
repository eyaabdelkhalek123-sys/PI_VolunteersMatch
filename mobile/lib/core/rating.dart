import 'package:flutter/material.dart';
import 'theme.dart';

/// Étoiles en lecture seule (0 à 5, demi-étoiles acceptées).
class StarRating extends StatelessWidget {
  const StarRating({super.key, required this.value, this.size = 18});
  final double value;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 1; i <= 5; i++)
        Icon(
          value >= i
              ? Icons.star_rounded
              : (value >= i - 0.5
              ? Icons.star_half_rounded
              : Icons.star_outline_rounded),
          size: size,
          color: AppColors.accent,
        ),
    ],
  );
}

/// « ★★★★☆ 4,3 (12 avis) » ou « Pas encore d'avis ».
class RatingSummaryRow extends StatelessWidget {
  const RatingSummaryRow(
      {super.key, required this.avg, required this.count, this.onDark = false});
  final double? avg;
  final int count;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final a = avg;
    final color = onDark ? Colors.white70 : AppColors.muted;
    if (a == null || count == 0) {
      return Text('Pas encore d’avis',
          style: TextStyle(color: color, fontSize: 13));
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        StarRating(value: a, size: 18),
        const SizedBox(width: 8),
        Text(
          '${a.toStringAsFixed(1).replaceAll('.', ',')} ($count avis)',
          style: TextStyle(
              color: onDark ? Colors.white : AppColors.text,
              fontWeight: FontWeight.w600,
              fontSize: 13),
        ),
      ],
    );
  }
}

/// Sélecteur de note de 1 à 5.
class StarPicker extends StatelessWidget {
  const StarPicker({super.key, required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (var i = 1; i <= 5; i++)
        IconButton(
          onPressed: () => onChanged(i),
          tooltip: '$i / 5',
          icon: Icon(
            value >= i ? Icons.star_rounded : Icons.star_outline_rounded,
            size: 36,
            color: AppColors.accent,
          ),
        ),
    ],
  );
}
