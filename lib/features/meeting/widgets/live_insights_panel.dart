import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:gmeeting/core/constants/constants.dart';
import 'package:gmeeting/services/nvidia_ai_service.dart';

/// Panel that shows live AI insights (summary + tasks) to all participants.
/// Data is synced via Firestore so everyone in the meeting sees the same thing.
class LiveInsightsPanel extends StatelessWidget {
  final String meetingId;
  final VoidCallback onClose;

  const LiveInsightsPanel({
    super.key,
    required this.meetingId,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.55,
      ),
      decoration: const BoxDecoration(
        color: Color(0xF0202124),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
