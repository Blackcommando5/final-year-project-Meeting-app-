class MeetingModel {
  final String meetingId;
  final String hostId;
  final DateTime createdAt;
  final DateTime? endedAt;
  final List<String> participants;
  final bool isActive;
  final Map<String, dynamic>? summary;

  MeetingModel({
    required this.meetingId,
    required this.hostId,
    required this.createdAt,
    this.endedAt,
    required this.participants,
    this.isActive = true,
    this.summary,
  });

  Map<String, dynamic> toMap() {
    return {
      'meetingId': meetingId,
      'hostId': hostId,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'endedAt': endedAt?.millisecondsSinceEpoch,
      'participants': participants,
      'isActive': isActive,
      if (summary != null) 'summary': summary,
    };
  }

  factory MeetingModel.fromMap(Map<String, dynamic> map) {
    return MeetingModel(
      meetingId: map['meetingId'] ?? '',
      hostId: map['hostId'] ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] ?? 0),
      endedAt: map['endedAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['endedAt'])
          : null,
      participants: List<String>.from(map['participants'] ?? []),
      isActive: map['isActive'] ?? false,
      summary: map['summary'] as Map<String, dynamic>?,
    );
  }

  MeetingModel copyWith({
    String? meetingId,
    String? hostId,
    DateTime? createdAt,
    DateTime? endedAt,
    List<String>? participants,
    bool? isActive,
    Map<String, dynamic>? summary,
  }) {
    return MeetingModel(
      meetingId: meetingId ?? this.meetingId,
      hostId: hostId ?? this.hostId,
      createdAt: createdAt ?? this.createdAt,
      endedAt: endedAt ?? this.endedAt,
      participants: participants ?? this.participants,
      isActive: isActive ?? this.isActive,
      summary: summary ?? this.summary,
    );
  }
}
