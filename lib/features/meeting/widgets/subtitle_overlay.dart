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
