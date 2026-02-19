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
