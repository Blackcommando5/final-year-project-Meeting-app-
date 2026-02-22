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
