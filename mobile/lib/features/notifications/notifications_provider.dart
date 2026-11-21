import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_service.dart';
import '../../models/notification.dart';

class NotificationsData {
  final int unread;
  final List<AppNotification> items;
  const NotificationsData(this.unread, this.items);
}

final notificationsProvider =
FutureProvider.autoDispose<NotificationsData>((ref) async {
  final res = await ApiService.instance.dio.get('/notifications/');
  final items = (res.data['results'] as List)
      .map((n) => AppNotification.fromJson(n))
      .toList();
  return NotificationsData(res.data['unread'] ?? 0, items);
});

/// Nombre de notifications non lues (pastille de la cloche).
final unreadCountProvider = FutureProvider.autoDispose<int>((ref) async {
  final res = await ApiService.instance.dio.get('/notifications/unread-count/');
  return res.data['unread'] ?? 0;
});

Future<void> markNotificationRead(int id) =>
    ApiService.instance.dio.post('/notifications/$id/read/');

Future<void> markAllNotificationsRead() =>
    ApiService.instance.dio.post('/notifications/read-all/');
