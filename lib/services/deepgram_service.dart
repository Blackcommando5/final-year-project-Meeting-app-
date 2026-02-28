import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Result from Deepgram with speaker info.
class DeepgramResult {
  final String transcript;
  final int speakerIndex;
  final bool isFinal;

  DeepgramResult({
    required this.transcript,
    this.speakerIndex = 0,
    this.isFinal = false,
  });
}

class DeepgramService {
  static String get _apiKey => dotenv.env['DEEPGRAM_API_KEY'] ?? '';
