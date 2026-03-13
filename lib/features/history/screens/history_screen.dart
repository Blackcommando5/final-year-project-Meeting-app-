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
                  ),
                ],
              ),
            );
          }

          final grouped = <String, List<MeetingModel>>{};
          for (final m in meetings) {
            final key = DateFormat('MMMM d, y').format(m.createdAt);
            grouped.putIfAbsent(key, () => []).add(m);
          }

          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 12),
            children: grouped.entries
                .map((entry) => _DateSection(
                      date: entry.key,
                      meetings: entry.value,
                    ))
                .toList(),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const Center(
          child: Text('Failed to load history.',
              style: TextStyle(color: AppColors.textSecondary)),
        ),
      ),
    );
  }
}

class _DateSection extends StatelessWidget {
  final String date;
  final List<MeetingModel> meetings;

  const _DateSection({required this.date, required this.meetings});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Text(
            date.toUpperCase(),
            style: const TextStyle(
              color: AppColors.textTertiary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
            ),
          ),
        ),
        ...meetings.map((m) => _HistoryTile(meeting: m)),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _HistoryTile extends ConsumerWidget {
  final MeetingModel meeting;
  const _HistoryTile({required this.meeting});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final startTime = DateFormat('h:mm a').format(meeting.createdAt);
    final endTime = meeting.endedAt != null
        ? DateFormat('h:mm a').format(meeting.endedAt!)
        : null;
    final hasSummary = meeting.summary != null;

    Duration? duration;
    if (meeting.endedAt != null) {
      duration = meeting.endedAt!.difference(meeting.createdAt);
    }

    String durationStr = '';
    if (duration != null) {
      final h = duration.inHours;
      final m = duration.inMinutes % 60;
      if (h > 0) {
        durationStr = '${h}h ${m}m';
      } else if (m > 0) {
        durationStr = '${m}m';
      } else {
        durationStr = '< 1m';
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: AppShadows.card,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _showOptions(context, ref),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: meeting.isActive
                          ? AppColors.primary.withValues(alpha: 0.1)
                          : AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      meeting.isActive
                          ? Icons.videocam
                          : Icons.videocam_off_outlined,
                      color: meeting.isActive
                          ? AppColors.primary
                          : AppColors.textSecondary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              meeting.meetingId,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                fontFamily: 'monospace',
                              ),
                            ),
                            const SizedBox(width: 6),
                            if (meeting.isActive) _buildBadge('Active', AppColors.secondary),
                            if (hasSummary) _buildBadge('AI Summary', AppColors.primary),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            const Icon(Icons.access_time,
                                size: 12, color: AppColors.textTertiary),
                            const SizedBox(width: 4),
                            Text(
                              endTime != null
                                  ? '$startTime – $endTime${durationStr.isNotEmpty ? ' ($durationStr)' : ''}'
                                  : 'Started at $startTime',
                              style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            const Icon(Icons.people_outline,
                                size: 12, color: AppColors.textTertiary),
                            const SizedBox(width: 4),
                            Text(
                              '${meeting.participants.length} participant${meeting.participants.length == 1 ? '' : 's'}',
                              style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right,
                      color: AppColors.textTertiary, size: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBadge(String text, Color color) {
    return Container(
      margin: const EdgeInsets.only(left: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(
            color: color, fontSize: 9, fontWeight: FontWeight.w600),
      ),
    );
  }

  void _showOptions(BuildContext context, WidgetRef ref) {
    final hasSummary = meeting.summary != null;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.divider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              Text(meeting.meetingId,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontFamily: 'monospace',
                      fontSize: 15)),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.copy),
                title: const Text('Copy meeting code'),
                onTap: () {
                  Navigator.pop(context);
                  Clipboard.setData(
                      ClipboardData(text: meeting.meetingId));
                  HapticFeedback.lightImpact();
                  showSnackBar(context, 'Meeting code copied!');
                },
              ),
              if (meeting.isActive)
                ListTile(
                  leading: const Icon(Icons.video_call,
                      color: AppColors.primary),
                  title: const Text('Rejoin meeting',
                      style: TextStyle(color: AppColors.primary)),
                  onTap: () {
                    Navigator.pop(context);
                    context.push('/meeting/${meeting.meetingId}');
                  },
                ),
              if (hasSummary)
                ListTile(
                  leading: const Icon(Icons.smart_toy,
                      color: AppColors.primary),
                  title: const Text('View AI Summary',
                      style: TextStyle(color: AppColors.primary)),
                  subtitle: const Text('Key points, actions & speaker breakdown',
                      style: TextStyle(fontSize: 12)),
                  onTap: () {
                    Navigator.pop(context);
                    _showSavedSummary(context);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSavedSummary(BuildContext context) {
    final s = MeetingSummary.fromMap(meeting.summary!);

    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => _SavedSummaryView(
        meetingId: meeting.meetingId,
        summary: s,
      ),
    ));
  }
}

// ─── Saved summary view ─────────────────────────────────────────────────────

class _SavedSummaryView extends StatelessWidget {
  final String meetingId;
  final MeetingSummary summary;

  const _SavedSummaryView({
    required this.meetingId,
    required this.summary,
  });

  @override
  Widget build(BuildContext context) {
    final durationMin = (summary.durationSeconds / 60).ceil();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('AI Summary'),
        actions: [
          IconButton(
            icon: const Icon(Icons.copy),
            tooltip: 'Copy summary',
            onPressed: () {
              final buffer = StringBuffer();
              buffer.writeln('Meeting Summary — $meetingId');
              buffer.writeln('=' * 40);
              buffer.writeln(summary.overallSummary);
              buffer.writeln();
              for (final p in summary.keyPoints) {
                buffer.writeln('  • $p');
              }
              if (summary.actionItems.isNotEmpty) {
                buffer.writeln('\nAction Items:');
                for (final a in summary.actionItems) {
                  buffer.writeln('  ☐ $a');
                }
              }
              Clipboard.setData(ClipboardData(text: buffer.toString()));
              showSnackBar(context, 'Summary copied!');
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.smart_toy,
                        color: AppColors.primary, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(meetingId,
                            style: const TextStyle(
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.w600,
                                fontSize: 14)),
                        const SizedBox(height: 2),
                        Text(
                          '$durationMin min · ${summary.speakerSummaries.length} speakers',
                          style: const TextStyle(
                              color: AppColors.textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            _buildSection(Icons.summarize, 'Summary', AppColors.primary,
                Text(summary.overallSummary, style: const TextStyle(fontSize: 14, height: 1.6))),

            if (summary.keyPoints.isNotEmpty) ...[
              const SizedBox(height: 16),
              _buildSection(
                Icons.lightbulb_outline,
                'Key Points',
                AppColors.warning,
                Column(
                  children: summary.keyPoints
                      .map((p) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('•  ', style: TextStyle(fontWeight: FontWeight.bold)),
                                Expanded(child: Text(p, style: const TextStyle(fontSize: 13.5, height: 1.4))),
                              ],
                            ),
                          ))
                      .toList(),
                ),
              ),
            ],

            if (summary.actionItems.isNotEmpty) ...[
              const SizedBox(height: 16),
              _buildSection(
                Icons.check_circle_outline,
                'Action Items',
                AppColors.secondary,
                Column(
                  children: summary.actionItems
                      .map((item) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Icons.radio_button_unchecked,
                                    size: 16, color: AppColors.secondary),
                                const SizedBox(width: 8),
                                Expanded(child: Text(item, style: const TextStyle(fontSize: 13.5, height: 1.4))),
                              ],
                            ),
                          ))
                      .toList(),
                ),
              ),
            ],

            if (summary.speakerSummaries.isNotEmpty) ...[
              const SizedBox(height: 20),
              const Text('Speaker Contributions',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              ...summary.speakerSummaries.entries.map((e) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: AppShadows.card,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 16,
                            backgroundColor: AppColors.primary,
                            child: Text(
                              e.key.isNotEmpty ? e.key[0].toUpperCase() : '?',
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(e.key, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                const SizedBox(height: 3),
                                Text(e.value, style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.textSecondary)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  )),
            ],

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(IconData icon, String title, Color color, Widget child) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 8),
            Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          ]),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
