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
        participants: [hostId],
        isActive: true,
      );
      await _firestore
          .collection('meetings')
          .doc(meetingId)
          .set(meeting.toMap());
      return meeting;
    } catch (e) {
      return null;
    }
  }

  /// Adds a participant to an existing meeting.
  Future<bool> joinMeeting(String meetingId, String userId) async {
    try {
      final doc =
          await _firestore.collection('meetings').doc(meetingId).get();
      if (!doc.exists) return false;

      await _firestore.collection('meetings').doc(meetingId).update({
        'participants': FieldValue.arrayUnion([userId]),
        'isActive': true,
      });
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Marks the meeting as ended.
  Future<void> endMeeting(String meetingId) async {
    try {
      await _firestore.collection('meetings').doc(meetingId).update({
        'isActive': false,
        'endedAt': DateTime.now().millisecondsSinceEpoch,
      });
    } catch (_) {}
  }
}
