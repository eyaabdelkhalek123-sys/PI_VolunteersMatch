import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_service.dart';
import '../../models/registration.dart';

final myRegistrationsProvider =
FutureProvider.autoDispose<List<Registration>>((ref) async {
  final res = await ApiService.instance.dio.get('/registrations/mine/');
  return (res.data as List).map((r) => Registration.fromJson(r)).toList();
});

Future<Registration> registerToEvent(int eventId) async {
  final res = await ApiService.instance.dio.post('/events/$eventId/register/');
  return Registration.fromJson(res.data);
}

Future<Registration> cancelRegistration(int registrationId) async {
  final res = await ApiService.instance.dio
      .post('/registrations/$registrationId/cancel/');
  return Registration.fromJson(res.data);
}

/// Phase 5 : historique des participations + total d'heures.
/// Seules les présences confirmées par l'association comptent.
class HistoryData {
  final double totalHours;
  final int attendedCount;
  final List<Registration> items;
  const HistoryData(this.totalHours, this.attendedCount, this.items);
}

final historyProvider = FutureProvider.autoDispose<HistoryData>((ref) async {
  final res = await ApiService.instance.dio.get('/registrations/history/');
  final items =
  (res.data['results'] as List).map((r) => Registration.fromJson(r)).toList();
  return HistoryData(
    (res.data['total_hours'] as num?)?.toDouble() ?? 0,
    res.data['attended_count'] ?? 0,
    items,
  );
});
