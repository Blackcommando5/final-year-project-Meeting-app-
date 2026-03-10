import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gmeeting/core/constants/constants.dart';
import 'package:gmeeting/core/utils/utils.dart';
import 'package:gmeeting/models/meeting_model.dart';
import 'package:gmeeting/models/transcript_entry.dart';
import 'package:gmeeting/providers/meeting_provider.dart';
import 'package:intl/intl.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(meetingHistoryProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Meeting History'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/home'),
        ),
      ),
      body: historyAsync.when(
        data: (meetings) {
          if (meetings.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: const BoxDecoration(
                      color: AppColors.surfaceVariant,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.video_call_outlined,
                        size: 40, color: AppColors.textTertiary),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'No meetings yet',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: AppColors.onSurface),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Start or join a meeting to see it here',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 14),
