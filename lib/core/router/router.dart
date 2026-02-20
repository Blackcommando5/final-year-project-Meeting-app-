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

