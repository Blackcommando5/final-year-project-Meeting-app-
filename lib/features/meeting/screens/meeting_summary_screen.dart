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

      // Save to Firestore
      await _saveSummary(summary);

      if (mounted) setState(() { _summary = summary; _isLoading = false; });
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = 'Failed to generate summary: $e';
        });
      }
    }
  }

  Future<void> _saveSummary(MeetingSummary summary) async {
    try {
      await FirebaseFirestore.instance
          .collection('meetings')
          .doc(widget.meetingId)
          .update({'summary': summary.toMap()});
    } catch (_) {}
  }

  void _copyFullSummary() {
    if (_summary == null) return;
    final buffer = StringBuffer();
    buffer.writeln('Meeting Summary — ${widget.meetingId}');
    buffer.writeln('=' * 40);
    buffer.writeln();
    buffer.writeln(_summary!.overallSummary);
    buffer.writeln();
    buffer.writeln('Key Points:');
    for (final point in _summary!.keyPoints) {
      buffer.writeln('  • $point');
    }
    if (_summary!.actionItems.isNotEmpty) {
      buffer.writeln();
      buffer.writeln('Action Items:');
      for (final item in _summary!.actionItems) {
        buffer.writeln('  ☐ $item');
      }
    }
    if (_summary!.speakerSummaries.isNotEmpty) {
      buffer.writeln();
      buffer.writeln('Speaker Summaries:');
      _summary!.speakerSummaries.forEach((speaker, text) {
        buffer.writeln('  $speaker: $text');
      });
    }
    Clipboard.setData(ClipboardData(text: buffer.toString()));
    showSnackBar(context, 'Summary copied to clipboard!');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Meeting Summary',
            style: TextStyle(fontWeight: FontWeight.bold)),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => context.go('/home'),
        ),
        actions: [
          if (_summary != null)
            IconButton(
              icon: const Icon(Icons.copy),
              tooltip: 'Copy summary',
              onPressed: _copyFullSummary,
            ),
        ],
      ),
      body: _isLoading
          ? _buildLoading()
          : _error != null
              ? _buildError()
              : _buildSummary(),
    );
  }

  Widget _buildLoading() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: AppColors.primary),
          SizedBox(height: 20),
          Text('NVIDIA AI is analyzing your meeting...',
              style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 15,
                  fontWeight: FontWeight.w500)),
          SizedBox(height: 8),
          Text('Generating summary, tasks & action items',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.info_outline,
                size: 48, color: AppColors.textSecondary),
            const SizedBox(height: 16),
            Text(_error!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: AppColors.textSecondary, fontSize: 14)),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => context.go('/home'),
              child: const Text('Go Home'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummary() {
    final s = _summary!;
    final durationMin = (s.durationSeconds / 60).ceil();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Meeting info header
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
                      Text(widget.meetingId,
                          style: const TextStyle(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w600,
                              fontSize: 14)),
                      const SizedBox(height: 2),
                      Text(
                        '$durationMin min · ${s.speakerSummaries.length} speakers · NVIDIA AI Summary',
                        style: const TextStyle(
                            color: AppColors.textSecondary, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Overall summary
          _SectionCard(
            icon: Icons.summarize,
            title: 'Overall Summary',
            color: AppColors.primary,
            child: Text(s.overallSummary,
                style: const TextStyle(
                    fontSize: 14, height: 1.6, color: AppColors.onSurface)),
          ),
          const SizedBox(height: 16),

          // Key points
          if (s.keyPoints.isNotEmpty) ...[
            _SectionCard(
              icon: Icons.lightbulb_outline,
              title: 'Key Points',
              color: const Color(0xFFFBBC04),
              child: Column(
                children: s.keyPoints
                    .map((p) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('•  ',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14)),
                              Expanded(
                                child: Text(p,
                                    style: const TextStyle(
                                        fontSize: 13.5, height: 1.4)),
                              ),
                            ],
                          ),
                        ))
                    .toList(),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Action items
          if (s.actionItems.isNotEmpty) ...[
            _SectionCard(
              icon: Icons.check_circle_outline,
              title: 'Action Items',
              color: AppColors.secondary,
              child: Column(
                children: s.actionItems
                    .map((item) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.radio_button_unchecked,
                                  size: 18,
                                  color: AppColors.secondary),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(item,
                                    style: const TextStyle(
                                        fontSize: 13.5, height: 1.4)),
                              ),
                            ],
                          ),
                        ))
                    .toList(),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Speaker summaries
          if (s.speakerSummaries.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.only(bottom: 12, top: 8),
              child: Text('Speaker Contributions',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.onSurface)),
            ),
            ...s.speakerSummaries.entries.map((entry) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.divider),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: AppColors.primary,
                          child: Text(
                            entry.key.isNotEmpty
                                ? entry.key[0].toUpperCase()
                                : '?',
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 14),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(entry.key,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14)),
                              const SizedBox(height: 4),
                              Text(entry.value,
                                  style: const TextStyle(
                                      fontSize: 13,
                                      height: 1.4,
                                      color: AppColors.textSecondary)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                )),
          ],

          const SizedBox(height: 24),

          // Go home button
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => context.go('/home'),
              icon: const Icon(Icons.home),
              label: const Text('Back to Home'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color color;
  final Widget child;

  const _SectionCard({
    required this.icon,
    required this.title,
    required this.color,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(width: 8),
              Text(title,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
