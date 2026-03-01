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

  WebSocketChannel? _channel;
  StreamController<DeepgramResult>? _resultController;
  bool _isConnected = false;

  /// Stream of transcription results with speaker info.
  Stream<DeepgramResult> get resultStream =>
      _resultController?.stream ?? const Stream.empty();

  bool get isConnected => _isConnected;

  /// Connect to Deepgram's real-time STT WebSocket with diarization.
  Future<void> connect({
    String language = 'en',
    int sampleRate = 16000,
    int channels = 1,
    String encoding = 'linear16',
    bool diarize = true,
  }) async {
    if (_isConnected) return;

    _resultController = StreamController<DeepgramResult>.broadcast();

