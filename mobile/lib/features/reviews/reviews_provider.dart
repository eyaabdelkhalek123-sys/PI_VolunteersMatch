import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_service.dart';
import '../../models/review.dart';

final pendingReviewsProvider =
FutureProvider.autoDispose<List<PendingReview>>((ref) async {
  final res = await ApiService.instance.dio.get('/reviews/pending/');
  return (res.data as List).map((r) => PendingReview.fromJson(r)).toList();
});

final givenReviewsProvider =
FutureProvider.autoDispose<List<Review>>((ref) async {
  final res = await ApiService.instance.dio.get('/reviews/given/');
  return (res.data as List).map((r) => Review.fromJson(r)).toList();
});

/// Profil public + avis reçus (bénévole ou association).
final publicProfileProvider =
FutureProvider.autoDispose.family<PublicProfile, int>((ref, id) async {
  final res = await ApiService.instance.dio.get('/profiles/$id/');
  return PublicProfile.fromJson(res.data);
});

Future<void> createReview({
  required int eventId,
  required int targetId,
  required int rating,
  required String comment,
}) =>
    ApiService.instance.dio.post('/reviews/', data: {
      'event': eventId,
      'target': targetId,
      'rating': rating,
      'comment': comment,
    });

Future<void> updateReview(int id,
    {required int rating, required String comment}) =>
    ApiService.instance.dio
        .patch('/reviews/$id/', data: {'rating': rating, 'comment': comment});

Future<void> deleteReview(int id) =>
    ApiService.instance.dio.delete('/reviews/$id/');

Future<void> reportReview(int id, String reason) => ApiService.instance.dio
    .post('/reviews/$id/report/', data: {'reason': reason});
