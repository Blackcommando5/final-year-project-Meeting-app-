import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppConstants {
  static const String appName = 'GMeeting';
  static String get agoraAppId => dotenv.env['AGORA_APP_ID'] ?? '';
}

class AppColors {
  // Brand
  static const Color primary = Color(0xFF1A73E8);
  static const Color primaryDark = Color(0xFF1557B0);
  static const Color primaryLight = Color(0xFF4A9AF5);
  static const Color secondary = Color(0xFF34A853);
  static const Color error = Color(0xFFEA4335);
  static const Color warning = Color(0xFFFBBC04);

  // Surfaces
  static const Color background = Color(0xFFF8F9FA);
