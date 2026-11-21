class Category {
  final int id;
  final String name;
  const Category({required this.id, required this.name});

  factory Category.fromJson(dynamic j) =>
      Category(id: j['id'], name: j['name'] ?? '');
}

class EventItem {
  final int id, category, associationId, capacity, registeredCount, placesLeft;
  final String title, description, location, city, status;
  final String categoryName, associationName;
  final bool autoConfirm;
  final DateTime start, end;
  final double durationHours;

  /// Inscription du bénévole connecté (null s'il n'est pas inscrit).
  final int? myRegistrationId;
  final String? myRegistrationStatus;
  final String? myRegistrationReason;
  final int? myWaitlistRank;

  const EventItem({
    required this.id,
    required this.category,
    required this.associationId,
    required this.capacity,
    required this.registeredCount,
    required this.placesLeft,
    required this.title,
    required this.description,
    required this.location,
    required this.city,
    required this.status,
    required this.categoryName,
    required this.associationName,
    required this.autoConfirm,
    required this.start,
    required this.end,
    required this.durationHours,
    this.myRegistrationId,
    this.myRegistrationStatus,
    this.myRegistrationReason,
    this.myWaitlistRank,
  });

  factory EventItem.fromJson(dynamic j) => EventItem(
    id: j['id'],
    category: j['category'],
    associationId: j['association_id'],
    capacity: j['capacity'],
    registeredCount: j['registered_count'] ?? 0,
    placesLeft: j['places_left'] ?? 0,
    title: j['title'] ?? '',
    description: j['description'] ?? '',
    location: j['location'] ?? '',
    city: j['city'] ?? '',
    status: j['status'] ?? 'published',
    categoryName: j['category_name'] ?? '',
    associationName: j['association_name'] ?? '',
    autoConfirm: j['auto_confirm'] ?? true,
    start: DateTime.parse(j['start']).toLocal(),
    end: DateTime.parse(j['end']).toLocal(),
    durationHours: (j['duration_hours'] as num).toDouble(),
    myRegistrationId: j['my_registration']?['id'],
    myRegistrationStatus: j['my_registration']?['status'],
    myRegistrationReason: j['my_registration']?['decision_reason'],
    myWaitlistRank: j['my_registration']?['waitlist_rank'],
  );

  bool get cancelled => status == 'cancelled';
  bool get full => placesLeft <= 0;
}