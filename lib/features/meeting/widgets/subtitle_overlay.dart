import 'dart:async';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';
import 'package:gmeeting/services/deepgram_service.dart';
import 'package:gmeeting/services/transcript_collector.dart';

class SubtitleOverlay extends StatefulWidget {
  final bool isEnabled;
  final RtcEngine? engine;
  final TranscriptCollector transcript;

  const SubtitleOverlay({
    super.key,
    this.isEnabled = false,
    this.engine,
    required this.transcript,
  });

  @override
  State<SubtitleOverlay> createState() => _SubtitleOverlayState();
}

class _SubtitleOverlayState extends State<SubtitleOverlay> {
  final DeepgramService _deepgram = DeepgramService();
  String _currentText = '';
  String _currentSpeaker = '';
  String _statusText = '';
  Timer? _clearTimer;
  StreamSubscription<DeepgramResult>? _resultSub;
  bool _isRegistered = false;

  @override
  void didUpdateWidget(SubtitleOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isEnabled && !oldWidget.isEnabled) {
      _startCaptions();
    } else if (!widget.isEnabled && oldWidget.isEnabled) {
      _stopCaptions();
    }
  }

  Future<void> _startCaptions() async {
    if (widget.engine == null) return;

    setState(() => _statusText = 'Connecting...');

    try {
      await _deepgram.connect(
        sampleRate: 16000,
        channels: 1,
        encoding: 'linear16',
        diarize: true,
      );

      _resultSub = _deepgram.resultStream.listen(
        (result) {
          if (!mounted) return;

          final speaker = widget.transcript.getSpeakerName(result.speakerIndex);

          setState(() {
            _currentText = result.transcript;
            _currentSpeaker = speaker;
            _statusText = '';
          });

          // Save final results to transcript collector
          if (result.isFinal) {
            widget.transcript.addEntry(speaker, result.transcript);

            _clearTimer?.cancel();
            _clearTimer = Timer(const Duration(seconds: 4), () {
              if (mounted) {
                setState(() {
                  _currentText = '';
                  _currentSpeaker = '';
                  if (widget.isEnabled) _statusText = 'Listening...';
                });
              }
            });
          }
        },
        onError: (e) {
          if (mounted) setState(() => _statusText = 'Connection error');
        },
      );

      // Register Agora audio frame observer
      if (!_isRegistered) {
        await widget.engine!.setRecordingAudioFrameParameters(
          sampleRate: 16000,
          channel: 1,
          mode: RawAudioFrameOpModeType.rawAudioFrameOpModeReadOnly,
          samplesPerCall: 1024,
        );

        widget.engine!.getMediaEngine().registerAudioFrameObserver(
          AudioFrameObserver(
            onRecordAudioFrame: (channelId, audioFrame) {
              if (widget.isEnabled && audioFrame.buffer != null) {
                _deepgram.sendAudio(audioFrame.buffer!);
              }
            },
          ),
        );
        _isRegistered = true;
      }

      if (mounted) setState(() => _statusText = 'Listening...');
    } catch (e) {
      if (mounted) setState(() => _statusText = 'Failed to connect');
    }
  }

  Future<void> _stopCaptions() async {
    _clearTimer?.cancel();
    await _resultSub?.cancel();
    _resultSub = null;

    if (_isRegistered && widget.engine != null) {
      try {
        widget.engine!.getMediaEngine()
            .unregisterAudioFrameObserver(AudioFrameObserver());
        _isRegistered = false;
      } catch (_) {}
    }

    await _deepgram.disconnect();

    if (mounted) {
      setState(() {
        _currentText = '';
        _currentSpeaker = '';
        _statusText = '';
      });
    }
  }

  @override
  void dispose() {
    _clearTimer?.cancel();
    _resultSub?.cancel();
    _deepgram.disconnect();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isEnabled) return const SizedBox.shrink();

    final hasText = _currentText.isNotEmpty;
    final displayText = hasText ? _currentText : _statusText;
    if (displayText.isEmpty) return const SizedBox.shrink();

    return Positioned(
      left: 16,
      right: 16,
      bottom: 140,
      child: Center(
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.9,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (hasText && _currentSpeaker.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    _currentSpeaker,
                    style: const TextStyle(
                      color: Color(0xFF8AB4F8),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!hasText && _statusText == 'Listening...') ...[
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.5,
                        color: Colors.white54,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      displayText,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: hasText ? Colors.white : Colors.white54,
                        fontSize: hasText ? 16 : 13,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
