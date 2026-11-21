import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../features/admin/admin_page.dart';
import '../features/association/attendance_page.dart';
import '../features/association/event_form_page.dart';
import '../features/association/event_requests_page.dart';
import '../features/association/my_event_page.dart';
import '../features/auth/auth_provider.dart';
import '../features/auth/forgot_password_page.dart';
import '../features/auth/login_page.dart';
import '../features/auth/register_page.dart';
import '../features/auth/splash_page.dart';
import '../features/contact/contact_page.dart';
import '../features/events/association_profile_page.dart';
import '../features/events/event_detail_page.dart';
import '../features/events/explore_page.dart';
import '../features/home/pending_page.dart';
import '../features/notifications/notifications_page.dart';
import '../features/participant/my_registrations_page.dart';
import '../features/profile/edit_profile_page.dart';
import '../features/profile/profile_page.dart';
import '../features/profile/public_profile_page.dart';
import '../features/reviews/reviews_page.dart';
import '../models/user.dart';

/// Page d'accueil correspondant au rôle de l'utilisateur.
String homeFor(AppUser u) {
  if (u.isAdmin) return '/admin';
  if (u.isAssociation) return u.isApproved ? '/association' : '/pending';
  return '/participant';
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen<AuthState>(authProvider, (_, __) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authProvider);
      final loc = state.matchedLocation;
      final isAuthRoute =
          loc == '/login' || loc == '/register' || loc == '/forgot-password';
      final isShared = loc == '/contact' ||
          loc.startsWith('/event/') ||
          loc.startsWith('/org/') ||
          loc.startsWith('/user/');

      if (auth.status == AuthStatus.checking) {
        return loc == '/splash' ? null : '/splash';
      }

      // Visiteur : accueil public, connexion, inscription, détails
      if (auth.status == AuthStatus.signedOut) {
        if (isAuthRoute || isShared || loc == '/explore') return null;
        return '/explore';
      }

      // Connecté : chaque rôle reste dans son espace
      final user = auth.user!;
      final target = homeFor(user);
      final blockedAsso = user.isAssociation && !user.isApproved;
      if (isAuthRoute || loc == '/splash' || loc == '/explore') return target;
      if (isShared) return null;
      if (loc.startsWith('/manage/')) {
        return (user.isAssociation && user.isApproved) ? null : target;
      }
      if (loc == '/my-registrations') {
        return user.role == 'participant' ? null : target;
      }
      // Pages communes à tous les comptes actifs
      if (loc == '/profile' ||
          loc == '/profile/edit' ||
          loc == '/notifications') {
        return (blockedAsso || (user.isAdmin && loc == '/notifications'))
            ? target
            : null;
      }
      if (loc == '/reviews') {
        return (user.isAdmin || blockedAsso) ? target : null;
      }
      return loc == target ? null : target;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashPage()),
      GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
      GoRoute(path: '/register', builder: (_, __) => const RegisterPage()),
      GoRoute(
          path: '/forgot-password',
          builder: (_, __) => const ForgotPasswordPage()),
      GoRoute(
          path: '/explore',
          builder: (_, __) => const ExplorePage(visitor: true)),
      GoRoute(
          path: '/participant',
          builder: (_, __) => const ExplorePage(visitor: false)),
      GoRoute(
          path: '/event/:id',
          builder: (_, s) =>
              EventDetailPage(eventId: int.parse(s.pathParameters['id']!))),
      GoRoute(
          path: '/org/:id',
          builder: (_, s) => AssociationProfilePage(
              associationId: int.parse(s.pathParameters['id']!))),
      GoRoute(
          path: '/user/:id',
          builder: (_, s) =>
              PublicProfilePage(userId: int.parse(s.pathParameters['id']!))),
      GoRoute(path: '/contact', builder: (_, __) => const ContactPage()),
      GoRoute(path: '/association', builder: (_, __) => const MyEventsPage()),
      GoRoute(path: '/manage/new', builder: (_, __) => const EventFormPage()),
      GoRoute(
          path: '/manage/edit/:id',
          builder: (_, s) =>
              EventFormPage(eventId: int.parse(s.pathParameters['id']!))),
      GoRoute(
          path: '/manage/registrations/:id',
          builder: (_, s) => EventRequestsPage(
              eventId: int.parse(s.pathParameters['id']!))),
      GoRoute(
          path: '/manage/attendance/:id',
          builder: (_, s) =>
              AttendancePage(eventId: int.parse(s.pathParameters['id']!))),
      GoRoute(path: '/admin', builder: (_, __) => const AdminPage()),
      GoRoute(path: '/pending', builder: (_, __) => const PendingPage()),
      GoRoute(
          path: '/my-registrations',
          builder: (_, __) => const MyRegistrationsPage()),
      GoRoute(path: '/profile', builder: (_, __) => const ProfilePage()),
      GoRoute(
          path: '/profile/edit', builder: (_, __) => const EditProfilePage()),
      GoRoute(
          path: '/notifications',
          builder: (_, __) => const NotificationsPage()),
      GoRoute(path: '/reviews', builder: (_, __) => const ReviewsPage()),
    ],
  );
});
