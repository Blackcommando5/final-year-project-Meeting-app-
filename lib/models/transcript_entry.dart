class TranscriptEntry {
  final String speaker;
  final String text;
  final DateTime timestamp;

  TranscriptEntry({
    required this.speaker,
    required this.text,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        'speaker': speaker,
        'text': text,
        'timestamp': timestamp.millisecondsSinceEpoch,
      };

  factory TranscriptEntry.fromMap(Map<String, dynamic> map) => TranscriptEntry(
        speaker: map['speaker'] ?? 'Unknown',
        text: map['text'] ?? '',
        timestamp:
            DateTime.fromMillisecondsSinceEpoch(map['timestamp'] ?? 0),
      );
}

class MeetingSummary {
  final String meetingId;
  final String overallSummary;
  final List<String> keyPoints;
  final List<String> actionItems;
  final Map<String, String> speakerSummaries;
  final DateTime generatedAt;
  final int durationSeconds;

  MeetingSummary({
    required this.meetingId,
    required this.overallSummary,
    required this.keyPoints,
    required this.actionItems,
    required this.speakerSummaries,
    required this.durationSeconds,
    DateTime? generatedAt,
  }) : generatedAt = generatedAt ?? DateTime.now();

