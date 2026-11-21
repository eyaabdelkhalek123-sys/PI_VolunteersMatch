import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_service.dart';
import '../../models/registration.dart';

/// Demandes d'inscription reçues pour un événement (association propriétaire).
/// La liste d'attente arrive déjà dans son ordre de passage.
final eventRequestsProvider = FutureProvider.autoDispose
    .family<List<RegistrationRequest>, int>((ref, eventId) async {
  final res =
  await ApiService.instance.dio.get('/events/$eventId/registrations/');
  return (res.data as List).map((r) => RegistrationRequest.fromJson(r)).toList();
});

Future<RegistrationRequest> acceptRequest(int registrationId) async {
  final res = await ApiService.instance.dio
      .post('/registrations/$registrationId/accept/');
  return RegistrationRequest.fromJson(res.data);
}

Future<RegistrationRequest> rejectRequest(int registrationId,
    {String reason = ''}) async {
  final res = await ApiService.instance.dio.post(
    '/registrations/$registrationId/reject/',
    data: {'reason': reason},
  );
  return RegistrationRequest.fromJson(res.data);
}

/// Phase 3 : liste d'attente -> inscrits (confirmée).
Future<RegistrationRequest> promoteRequest(int registrationId) async {
  final res = await ApiService.instance.dio
      .post('/registrations/$registrationId/promote/');
  return RegistrationRequest.fromJson(res.data);
}

/// Phase 3 : monte ('up') ou descend ('down') d'un rang dans la file.
Future<RegistrationRequest> moveInWaitlist(
    int registrationId, String direction) async {
  final res = await ApiService.instance.dio.post(
    '/registrations/$registrationId/move/',
    data: {'direction': direction},
  );
  return RegistrationRequest.fromJson(res.data);
}

/// Phase 4 : présence d'un bénévole confirmé.
/// [attendance] : 'present' | 'absent' | 'unknown'. [hours] facultatif
/// (par défaut : durée de l'événement).
Future<RegistrationRequest> markAttendance(int registrationId,
    String attendance, {double? hours}) async {
  final res = await ApiService.instance.dio.post(
    '/registrations/$registrationId/attendance/',
    data: {'attendance': attendance, if (hours != null) 'hours': hours},
  );
  return RegistrationRequest.fromJson(res.data);
}

/// Marque présents tous les confirmés non encore renseignés.
Future<int> markAllPresent(int eventId) async {
  final res = await ApiService.instance.dio
      .post('/events/$eventId/attendance/present-all/');
  return res.data['updated'] ?? 0;
}
