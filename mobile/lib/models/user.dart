class AppUser {
  final int id;
  final String email, firstName, lastName, role;
  final String phone, city, description, website;
  final String birthDate, skills, organizationName, address;
  final String registrationNumber, domains, rejectionReason, photoUrl;
  final bool isApproved;
  final double? ratingAvg;
  final int ratingCount;
  final double totalHours;

  const AppUser({
    required this.id,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.role,
    required this.phone,
    required this.city,
    required this.description,
    required this.website,
    required this.birthDate,
    required this.skills,
    required this.organizationName,
    required this.address,
    required this.registrationNumber,
    required this.domains,
    required this.rejectionReason,
    required this.photoUrl,
    required this.isApproved,
    required this.ratingAvg,
    required this.ratingCount,
    required this.totalHours,
  });

  factory AppUser.fromJson(dynamic j) => AppUser(
    id: j['id'],
    email: j['email'] ?? '',
    firstName: j['first_name'] ?? '',
    lastName: j['last_name'] ?? '',
    role: j['role'] ?? 'participant',
    phone: j['phone'] ?? '',
    city: j['city'] ?? '',
    description: j['description'] ?? '',
    website: j['website'] ?? '',
    birthDate: j['birth_date'] ?? '',
    skills: j['skills'] ?? '',
    organizationName: j['organization_name'] ?? '',
    address: j['address'] ?? '',
    registrationNumber: j['registration_number'] ?? '',
    domains: j['domains'] ?? '',
    rejectionReason: j['rejection_reason'] ?? '',
    photoUrl: (j['photo'] ?? '').toString(),
    isApproved: j['is_approved'] ?? true,
    ratingAvg: (j['rating_avg'] as num?)?.toDouble(),
    ratingCount: j['rating_count'] ?? 0,
    totalHours: (j['total_hours'] as num?)?.toDouble() ?? 0,
  );

  bool get isAssociation => role == 'association';
  bool get isAdmin => role == 'admin';
  bool get isParticipant => role == 'participant';

  /// Association dont la demande a été refusée par l'administrateur.
  bool get isRejected =>
      isAssociation && !isApproved && rejectionReason.isNotEmpty;

  String get fullName {
    final n = '$firstName $lastName'.trim();
    return n.isEmpty ? email : n;
  }

  /// Nom affiché : le nom de l'association, sinon le nom de la personne.
  String get displayName =>
      (isAssociation && organizationName.isNotEmpty) ? organizationName : fullName;

  String get initials {
    final src = displayName.trim();
    if (src.isEmpty) return '?';
    final parts = src.split(RegExp(r'\s+'));
    final s = parts.length > 1 ? '${parts[0][0]}${parts[1][0]}' : parts[0][0];
    return s.toUpperCase();
  }

  String get roleLabel => switch (role) {
    'association' => 'Association',
    'admin' => 'Administrateur',
    _ => 'Bénévole',
  };
}
