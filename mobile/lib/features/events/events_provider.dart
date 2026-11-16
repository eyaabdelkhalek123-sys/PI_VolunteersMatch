import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_service.dart';
import '../../core/format.dart';
import '../../models/event.dart';

class EventFilters {
  final String search, city;
  final int? categoryId;
  final DateTime? date;

  const EventFilters(
      {this.search = '', this.city = '', this.categoryId, this.date});

  EventFilters copyWith({
    String? search,
    String? city,
    int? categoryId,
    DateTime? date,
    bool clearCategory = false,
    bool clearDate = false,
  }) =>
      EventFilters(
        search: search ?? this.search,
        city: city ?? this.city,
        categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
        date: clearDate ? null : (date ?? this.date),
      );

  bool get isEmpty =>
      search.trim().isEmpty &&
          city.trim().isEmpty &&
          categoryId == null &&
          date == null;

  Map<String, dynamic> toQuery() => {
    if (search.trim().isNotEmpty) 'search': search.trim(),
    if (city.trim().isNotEmpty) 'city': city.trim(),
    if (categoryId != null) 'category': categoryId,
    if (date != null) 'date': isoDate(date!),
  };
}

class FiltersNotifier extends Notifier<EventFilters> {
  @override
  EventFilters build() => const EventFilters();
  void update(EventFilters f) => state = f;
}

final filtersProvider =
NotifierProvider<FiltersNotifier, EventFilters>(FiltersNotifier.new);

List<EventItem> _events(dynamic data) =>
    (data as List).map((e) => EventItem.fromJson(e)).toList();

final eventsProvider = FutureProvider.autoDispose<List<EventItem>>((ref) async {
  final f = ref.watch(filtersProvider);
  final res = await ApiService.instance.dio
      .get('/events/', queryParameters: f.toQuery());
  return _events(res.data);
});

final categoriesProvider =
FutureProvider.autoDispose<List<Category>>((ref) async {
  final res = await ApiService.instance.dio.get('/categories/');
  return (res.data as List).map((c) => Category.fromJson(c)).toList();
});

final myEventsProvider =
FutureProvider.autoDispose<List<EventItem>>((ref) async {
  final res = await ApiService.instance.dio.get('/events/mine/');
  return _events(res.data);
});

final eventDetailProvider =
FutureProvider.autoDispose.family<EventItem, int>((ref, id) async {
  final res = await ApiService.instance.dio.get('/events/$id/');
  return EventItem.fromJson(res.data);
});

final associationProvider =
FutureProvider.autoDispose.family<Map<String, dynamic>, int>(
        (ref, id) async {
      final res = await ApiService.instance.dio.get('/associations/$id/');
      return Map<String, dynamic>.from(res.data);
    });

final associationEventsProvider =
FutureProvider.autoDispose.family<List<EventItem>, int>((ref, id) async {
  final res = await ApiService.instance.dio
      .get('/events/', queryParameters: {'association': id});
  return _events(res.data);
});