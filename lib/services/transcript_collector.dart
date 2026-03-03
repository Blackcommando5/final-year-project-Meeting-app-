import 'package:gmeeting/models/transcript_entry.dart';

/// Collects transcript entries during a meeting session.
class TranscriptCollector {
  final List<TranscriptEntry> _entries = [];
  final Map<int, String> _speakerNames = {};

  List<TranscriptEntry> get entries => List.unmodifiable(_entries);

  /// Map Deepgram speaker index to a display name.
  void setSpeakerName(int speakerIndex, String name) {
    _speakerNames[speakerIndex] = name;
  }

  String getSpeakerName(int speakerIndex) {
    return _speakerNames[speakerIndex] ?? 'Speaker ${speakerIndex + 1}';
  }

  /// Add a transcript entry.
  void addEntry(String speaker, String text) {
    if (text.trim().isEmpty) return;

    // Merge with previous entry if same speaker and within 3 seconds
    if (_entries.isNotEmpty && _entries.last.speaker == speaker) {
