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
