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
