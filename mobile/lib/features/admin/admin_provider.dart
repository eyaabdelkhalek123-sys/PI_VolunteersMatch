import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_service.dart';

typedef Json = Map<String, dynamic>;

List<Json> _list(dynamic data) =>
    (data as List).map((e) => Map<String, dynamic>.from(e)).toList();

/// Statistiques du tableau de bord.
final adminStatsProvider = FutureProvider.autoDispose<Json>((ref) async {
  final res = await ApiService.instance.dio.get('/admin/stats/');
  return Map<String, dynamic>.from(res.data);
});

/// Associations : status = pending | rejected | approved.
final adminAssociationsProvider =
FutureProvider.autoDispose.family<List<Json>, String>((ref, status) async {
  final res = await ApiService.instance.dio
      .get('/admin/associations/', queryParameters: {'status': status});
  return _list(res.data);
});

/// Utilisateurs : clé = (recherche, rôle, bloqués seulement).
final adminUsersProvider = FutureProvider.autoDispose
    .family<List<Json>, (String, String, bool)>((ref, key) async {
  final res = await ApiService.instance.dio.get('/admin/users/',
      queryParameters: {
        if (key.$1.isNotEmpty) 'q': key.$1,
        if (key.$2.isNotEmpty) 'role': key.$2,
        if (key.$3) 'blocked': '1',
      });
  return _list(res.data);
});

/// Avis : true = seulement les signalés.
final adminReviewsProvider =
FutureProvider.autoDispose.family<List<Json>, bool>((ref, reported) async {
  final res = await ApiService.instance.dio.get('/admin/reviews/',
      queryParameters: {if (reported) 'reported': '1'});
  return _list(res.data);
});

/// Participations avec présence confirmée (attestations).
final adminAttestationsProvider =
FutureProvider.autoDispose.family<List<Json>, String>((ref, q) async {
  final res = await ApiService.instance.dio
      .get('/admin/registrations/', queryParameters: {if (q.isNotEmpty) 'q': q});
  return _list(res.data);
});

final _dio = ApiService.instance.dio;

Future<void> approveAssociation(int id) =>
    _dio.post('/admin/associations/$id/approve/');

Future<void> rejectAssociation(int id, String reason) =>
    _dio.post('/admin/associations/$id/reject/', data: {'reason': reason});

Future<void> setUserBlocked(int id, bool blocked) =>
    _dio.post('/admin/users/$id/${blocked ? 'block' : 'unblock'}/');

Future<void> deleteUser(int id) => _dio.delete('/admin/users/$id/');

Future<void> updateUser(int id, Json data) =>
    _dio.patch('/admin/users/$id/', data: data);

Future<void> deleteReviewAdmin(int id) => _dio.delete('/admin/reviews/$id/');

Future<void> dismissReport(int id) => _dio.post('/admin/reviews/$id/dismiss/');

Future<int> sendReminders() async {
  final res = await _dio.post('/admin/reminders/');
  return res.data['sent'] ?? 0;
}
