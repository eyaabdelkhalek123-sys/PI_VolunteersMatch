import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../features/admin/admin_page.dart';
import '../features/association/event_form_page.dart';
import '../features/association/my_event_page.dart';
import '../features/auth/auth_provider.dart';
import '../features/auth/login_page.dart';
import '../features/auth/register_page.dart';
import '../features/auth/splash_page.dart';
import '../features/contact/contact_page.dart';
import '../features/events/association_profile_page.dart';
import '../features/events/event_detail_page.dart';
import '../features/events/explore_page.dart';
import '../features/home/pending_page.dart';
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
      final isAuthRoute = loc == '/login' || loc == '/register';
      final isShared = loc == '/contact' ||
          loc.startsWith('/event/') ||
          loc.startsWith('/org/');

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
      if (isAuthRoute || loc == '/splash' || loc == '/explore') return target;
      if (isShared) return null;
      if (loc.startsWith('/manage/')) {
        return (user.isAssociation && user.isApproved) ? null : target;
      }
      return loc == target ? null : target;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashPage()),
      GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
      GoRoute(path: '/register', builder: (_, __) => const RegisterPage()),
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
      GoRoute(path: '/contact', builder: (_, __) => const ContactPage()),
      GoRoute(path: '/association', builder: (_, __) => const MyEventsPage()),
      GoRoute(path: '/manage/new', builder: (_, __) => const EventFormPage()),
      GoRoute(
          path: '/manage/edit/:id',
          builder: (_, s) =>
              EventFormPage(eventId: int.parse(s.pathParameters['id']!))),
      GoRoute(path: '/admin', builder: (_, __) => const AdminPage()),
      GoRoute(path: '/pending', builder: (_, __) => const PendingPage()),
    ],
  );
});