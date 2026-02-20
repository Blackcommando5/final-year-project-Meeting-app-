import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gmeeting/core/router/router.dart';
import 'package:gmeeting/core/themes/themes.dart';
import 'package:gmeeting/firebase_options.dart';

/// ─── Setup checklist ──────────────────────────────────────────────────────
///
/// 1. Firebase:
///    Run `flutterfire configure` in this project to generate
///    `lib/firebase_options.dart`, then update initializeApp() below.
///    See: https://firebase.google.com/docs/flutter/setup
///
/// 2. Agora video:
///    - Create a free account at https://console.agora.io
///    - Create a project and copy the App ID
///    - Paste it into AppConstants.agoraAppId in core/constants/constants.dart
///    - Set your Agora project to "Testing" mode (no token) for quick start
///
/// 3. Android permissions — already declared in AndroidManifest.xml by
///    permission_handler; verify CAMERA & RECORD_AUDIO are present.
///
/// 4. iOS permissions — add NSCameraUsageDescription &
///    NSMicrophoneUsageDescription to ios/Runner/Info.plist.
/// ──────────────────────────────────────────────────────────────────────────

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: ".env");

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(
    const ProviderScope(
      child: GMeetingApp(),
    ),
  );
}

class GMeetingApp extends ConsumerWidget {
  const GMeetingApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'GMeeting',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: router,
    );
  }
}
