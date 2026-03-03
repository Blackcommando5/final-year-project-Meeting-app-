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
      final last = _entries.last;
      final gap = DateTime.now().difference(last.timestamp).inSeconds;
      if (gap < 3) {
        _entries[_entries.length - 1] = TranscriptEntry(
          speaker: speaker,
          text: '${last.text} $text',
          timestamp: last.timestamp,
        );
        return;
      }
    }

    _entries.add(TranscriptEntry(speaker: speaker, text: text));
  }

  /// Get all unique speakers.
  List<String> get speakers {
    return _entries.map((e) => e.speaker).toSet().toList();
  }

  /// Get entries for a specific speaker.
  List<TranscriptEntry> entriesForSpeaker(String speaker) {
    return _entries.where((e) => e.speaker == speaker).toList();
  }

  /// Build a formatted transcript string for AI processing.
  String buildFullTranscript() {
    if (_entries.isEmpty) return '';

    final buffer = StringBuffer();
    for (final entry in _entries) {
      final time = '${entry.timestamp.hour.toString().padLeft(2, '0')}:'
          '${entry.timestamp.minute.toString().padLeft(2, '0')}:'
          '${entry.timestamp.second.toString().padLeft(2, '0')}';
      buffer.writeln('[$time] ${entry.speaker}: ${entry.text}');
    }
    return buffer.toString();
  }

  /// Check if there's enough content to summarize.
  bool get hasContent => _entries.isNotEmpty;

  int get entryCount => _entries.length;

  void clear() {
    _entries.clear();
    _speakerNames.clear();
  }
}
