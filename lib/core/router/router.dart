import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gmeeting/features/auth/screens/login_screen.dart';
import 'package:gmeeting/features/auth/screens/register_screen.dart';
import 'package:gmeeting/features/history/screens/history_screen.dart';
import 'package:gmeeting/features/home/screens/home_screen.dart';
import 'package:gmeeting/features/meeting/screens/meeting_screen.dart';
import 'package:gmeeting/providers/auth_provider.dart';

// A ChangeNotifier that notifies GoRouter whenever the auth state changes.
class _AuthNotifier extends ChangeNotifier {
  _AuthNotifier(Ref ref) {
    ref.listen(authStateChangesProvider, (_, __) => notifyListeners());
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final authNotifier = _AuthNotifier(ref);

  return GoRouter(
    initialLocation: '/login',
    refreshListenable: authNotifier,
    redirect: (context, state) {
      final isLoggedIn =
          ref.read(authStateChangesProvider).asData?.value != null;
      final loc = state.matchedLocation;

      final isAuthRoute = loc == '/login' || loc == '/register';

      if (!isLoggedIn && !isAuthRoute) return '/login';
      if (isLoggedIn && isAuthRoute) return '/home';
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (_, __) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (_, __) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/home',
        builder: (_, __) => const HomeScreen(),
      ),
      GoRoute(
        path: '/meeting/:meetingId',
        builder: (_, state) {
          final id = state.pathParameters['meetingId']!;
          return MeetingScreen(meetingId: id);
        },
      ),
      GoRoute(
        path: '/history',
        builder: (_, __) => const HistoryScreen(),
      ),
    ],
  );
});
