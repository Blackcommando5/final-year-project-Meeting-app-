import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:gmeeting/core/constants/constants.dart';
import 'package:gmeeting/core/utils/utils.dart';
import 'package:gmeeting/models/transcript_entry.dart';
import 'package:gmeeting/services/nvidia_ai_service.dart';
import 'package:gmeeting/services/transcript_collector.dart';

class MeetingSummaryScreen extends StatefulWidget {
  final String meetingId;
  final TranscriptCollector transcript;
  final int durationSeconds;

  const MeetingSummaryScreen({
    super.key,
    required this.meetingId,
    required this.transcript,
    required this.durationSeconds,
  });

  @override
  State<MeetingSummaryScreen> createState() => _MeetingSummaryScreenState();
}

class _MeetingSummaryScreenState extends State<MeetingSummaryScreen> {
  final NvidiaAiService _nvidiaAi = NvidiaAiService();
  MeetingSummary? _summary;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _generateSummary();
  }

  Future<void> _generateSummary() async {
    if (!widget.transcript.hasContent) {
      setState(() {
        _isLoading = false;
        _error = 'No transcript was recorded. Enable captions (CC) during the meeting to get a summary.';
      });
      return;
    }

    try {
      final summary = await _nvidiaAi.generateSummary(
        meetingId: widget.meetingId,
        transcript: widget.transcript.buildFullTranscript(),
        speakers: widget.transcript.speakers,
        durationSeconds: widget.durationSeconds,
      );
