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

    final url =
      'wss://api.deepgram.com/v1/listen'
      '?encoding=$encoding'
      '&sample_rate=$sampleRate'
      '&channels=$channels'
      '&language=$language'
      '&model=nova-3'
      '&punctuate=true'
      '&interim_results=true'
      '&endpointing=300'
      '&diarize=$diarize'
      '&smart_format=true';

    try {
      _channel = IOWebSocketChannel.connect(
        Uri.parse(url),
        headers: {
          'Authorization': 'Token $_apiKey',
        },
      );

      await _channel!.ready;
      _isConnected = true;

      _channel!.stream.listen(
        (message) => _handleMessage(message),
        onError: (error) {
          _isConnected = false;
          _resultController?.addError(error);
        },
        onDone: () {
          _isConnected = false;
        },
      );
    } catch (e) {
      _isConnected = false;
      _resultController?.addError(e);
    }
  }

  void _handleMessage(dynamic message) {
    try {
      final json = jsonDecode(message as String) as Map<String, dynamic>;

      if (json['type'] == 'Results') {
        final isFinal = json['is_final'] as bool? ?? false;
        final channel = json['channel'] as Map<String, dynamic>?;
        if (channel == null) return;

        final alternatives = channel['alternatives'] as List?;
        if (alternatives == null || alternatives.isEmpty) return;

        final alt = alternatives[0] as Map<String, dynamic>;
        final transcript = alt['transcript'] as String? ?? '';

        // Extract speaker from words (diarization)
        int speakerIndex = 0;
        final words = alt['words'] as List?;
        if (words != null && words.isNotEmpty) {
          speakerIndex = (words[0]['speaker'] as int?) ?? 0;
        }

        if (transcript.isNotEmpty) {
          _resultController?.add(DeepgramResult(
            transcript: transcript,
            speakerIndex: speakerIndex,
            isFinal: isFinal,
          ));
        }
      }
    } catch (_) {}
  }

  /// Send raw PCM audio data to Deepgram.
  void sendAudio(Uint8List audioData) {
    if (!_isConnected || _channel == null) return;
    try {
      _channel!.sink.add(audioData);
    } catch (_) {}
  }

  /// Disconnect from Deepgram.
  Future<void> disconnect() async {
    _isConnected = false;
    try {
      _channel?.sink.add(jsonEncode({'type': 'CloseStream'}));
      await _channel?.sink.close();
    } catch (_) {}
    _channel = null;
    await _resultController?.close();
    _resultController = null;
  }
}
