class Review {
  final int id, eventId, authorId, targetId, rating;
  final String eventTitle, authorName, authorRole, targetName, comment;
  final bool reported;
  final String reportReason;
  final DateTime createdAt;

  const Review({
    required this.id,
    required this.eventId,
    required this.authorId,
    required this.targetId,
    required this.rating,
    required this.eventTitle,
    required this.authorName,
    required this.authorRole,
    required this.targetName,
    required this.comment,
    required this.reported,
    required this.reportReason,
    required this.createdAt,
  });

  factory Review.fromJson(dynamic j) => Review(
    id: j['id'],
    eventId: j['event_id'] ?? 0,
    authorId: j['author_id'] ?? 0,
    targetId: j['target_id'] ?? 0,
    rating: j['rating'] ?? 0,
    eventTitle: j['event_title'] ?? '',
    authorName: j['author_name'] ?? '',
    authorRole: j['author_role'] ?? '',
    targetName: j['target_name'] ?? '',
    comment: j['comment'] ?? '',
    reported: j['reported'] ?? false,
    reportReason: j['report_reason'] ?? '',
    createdAt: DateTime.parse(j['created_at']).toLocal(),
  );
}

/// Avis encore possible (bénévole présent ou association d'une mission faite).
class PendingReview {
  final int eventId, targetId;
  final String eventTitle, targetName;
  final DateTime eventStart;

  const PendingReview({
    required this.eventId,
    required this.targetId,
    required this.eventTitle,
    required this.targetName,
    required this.eventStart,
  });

  factory PendingReview.fromJson(dynamic j) => PendingReview(
    eventId: j['event_id'],
    targetId: j['target_id'],
    eventTitle: j['event_title'] ?? '',
    targetName: j['target_name'] ?? '',
    eventStart: DateTime.parse(j['event_start']).toLocal(),
  );
}

/// Profil public (bénévole ou association) avec note moyenne et avis reçus.
class PublicProfile {
  final int id, ratingCount;
  final String role, name, city, photoUrl;
  final String description, website, domains, skills;
  final double? ratingAvg;
  final double totalHours;
  final List<Review> reviews;

  const PublicProfile({
    required this.id,
    required this.ratingCount,
    required this.role,
    required this.name,
    required this.city,
    required this.photoUrl,
    required this.description,
    required this.website,
    required this.domains,
    required this.skills,
    required this.ratingAvg,
    required this.totalHours,
    required this.reviews,
  });

  factory PublicProfile.fromJson(dynamic j) => PublicProfile(
    id: j['id'],
    ratingCount: j['rating_count'] ?? 0,
    role: j['role'] ?? '',
    name: j['name'] ?? '',
    city: j['city'] ?? '',
    photoUrl: (j['photo'] ?? '').toString(),
    description: j['description'] ?? '',
    website: j['website'] ?? '',
    domains: j['domains'] ?? '',
    skills: j['skills'] ?? '',
    ratingAvg: (j['rating_avg'] as num?)?.toDouble(),
    totalHours: (j['total_hours'] as num?)?.toDouble() ?? 0,
    reviews: ((j['reviews'] ?? []) as List).map((r) => Review.fromJson(r)).toList(),
  );

  bool get isAssociation => role == 'association';
}
