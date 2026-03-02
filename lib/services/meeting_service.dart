import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:gmeeting/models/meeting_model.dart';
import 'package:uuid/uuid.dart';

class MeetingService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final _uuid = const Uuid();

  /// Creates a new meeting and returns the model.
  Future<MeetingModel?> createMeeting(String hostId) async {
    try {
      // Generate a readable 10-char alphanumeric ID
      final raw = _uuid.v4().replaceAll('-', '').toUpperCase();
      final meetingId =
          '${raw.substring(0, 3)}-${raw.substring(3, 7)}-${raw.substring(7, 10)}';

      final meeting = MeetingModel(
        meetingId: meetingId,
        hostId: hostId,
        createdAt: DateTime.now(),
