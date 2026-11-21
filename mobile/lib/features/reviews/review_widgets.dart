import 'package:flutter/material.dart';
import '../../core/format.dart';
import '../../core/rating.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../models/review.dart';

/// Note + commentaire saisis dans la boîte de dialogue.
class ReviewInput {
  final int rating;
  final String comment;
  const ReviewInput(this.rating, this.comment);
}

/// Ouvre la boîte de dialogue de notation. Renvoie null si annulé.
Future<ReviewInput?> showReviewDialog(
    BuildContext context, {
      required String targetName,
      int initialRating = 0,
      String initialComment = '',
    }) =>
    showDialog<ReviewInput>(
      context: context,
      builder: (_) => _ReviewDialog(
        targetName: targetName,
        initialRating: initialRating,
        initialComment: initialComment,
      ),
    );

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog({
    required this.targetName,
    required this.initialRating,
    required this.initialComment,
  });
  final String targetName, initialComment;
  final int initialRating;

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  late int _rating = widget.initialRating;
  late final TextEditingController _comment =
  TextEditingController(text: widget.initialComment);
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Noter ${widget.targetName}'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              StarPicker(
                value: _rating,
                onChanged: (v) => setState(() {
                  _rating = v;
                  _error = null;
                }),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(_error!,
                      style: const TextStyle(
                          color: AppColors.danger, fontSize: 13)),
                ),
              TextField(
                controller: _comment,
                maxLines: 4,
                maxLength: 500,
                decoration: const InputDecoration(
                  hintText: 'Votre avis (facultatif)',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(110, 44)),
          onPressed: () {
            if (_rating < 1) {
              setState(() => _error = 'Choisissez une note de 1 à 5.');
              return;
            }
            Navigator.pop(
                context, ReviewInput(_rating, _comment.text.trim()));
          },
          child: const Text('Envoyer'),
        ),
      ],
    );
  }
}

/// Carte d'un avis (auteur, note, commentaire, événement concerné).
class ReviewTile extends StatelessWidget {
  const ReviewTile({
    super.key,
    required this.review,
    this.showTarget = false,
    this.trailing,
    this.footer,
  });

  final Review review;

  /// true : affiche « Avis pour X » (avis donnés) au lieu de l'auteur.
  final bool showTarget;
  final Widget? trailing;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final who = showTarget ? 'Pour ${review.targetName}' : review.authorName;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(who,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15)),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 4),
          StarRating(value: review.rating.toDouble(), size: 18),
          if (review.comment.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(review.comment, style: const TextStyle(height: 1.4)),
          ],
          const SizedBox(height: 8),
          Text('${review.eventTitle} · ${fmtDate(review.createdAt)}',
              style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          if (footer != null) footer!,
        ],
      ),
    );
  }
}

/// Liste d'avis, ou message « aucun avis ».
class ReviewList extends StatelessWidget {
  const ReviewList({super.key, required this.reviews});
  final List<Review> reviews;

  @override
  Widget build(BuildContext context) {
    if (reviews.isEmpty) {
      return const EmptyState(
        icon: Icons.rate_review_outlined,
        title: 'Aucun avis pour le moment',
        message: 'Les avis laissés après une mission apparaîtront ici.',
      );
    }
    return Column(
      children: [
        for (final r in reviews)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ReviewTile(review: r),
          ),
      ],
    );
  }
}
