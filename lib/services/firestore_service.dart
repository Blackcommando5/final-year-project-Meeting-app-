import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:gmeeting/models/meeting_model.dart';
import 'package:gmeeting/models/message_model.dart';
import 'package:gmeeting/models/user_model.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ─── Users ───────────────────────────────────────────────────────────────

  Future<UserModel?> getUserData(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      if (!doc.exists) return null;
      return UserModel.fromMap(doc.data()!);
    } catch (e) {
      return null;
    }
  }

  Stream<UserModel?> userStream(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .snapshots()
        .map((doc) => doc.exists ? UserModel.fromMap(doc.data()!) : null);
  }

  Future<void> updateLastSeen(String uid) async {
    await _firestore.collection('users').doc(uid).update({
      'lastSeen': DateTime.now().millisecondsSinceEpoch,
    });
  }

  // ─── Meetings ─────────────────────────────────────────────────────────────

  Future<MeetingModel?> getMeetingById(String meetingId) async {
    try {
      final doc =
          await _firestore.collection('meetings').doc(meetingId).get();
      if (!doc.exists) return null;
      return MeetingModel.fromMap(doc.data()!);
    } catch (e) {
      return null;
    }
  }

  Stream<List<MeetingModel>> getMeetingHistory(String userId) {
    return _firestore
        .collection('meetings')
        .where('participants', arrayContains: userId)
        .orderBy('createdAt', descending: true)
        .limit(30)
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => MeetingModel.fromMap(d.data())).toList());
  }

  Future<void> addParticipant(String meetingId, String userId) async {
    await _firestore.collection('meetings').doc(meetingId).update({
      'participants': FieldValue.arrayUnion([userId]),
    });
  }

  Future<void> endMeeting(String meetingId) async {
    await _firestore.collection('meetings').doc(meetingId).update({
      'isActive': false,
      'endedAt': DateTime.now().millisecondsSinceEpoch,
    });
  }

  // ─── Live Insights ──────────────────────────────────────────────────────

  /// Save live AI insight for a meeting (all participants see the same one).
  Future<void> saveLiveInsight(
      String meetingId, Map<String, dynamic> insight) async {
    await _firestore
        .collection('meetings')
        .doc(meetingId)
        .collection('insights')
        .doc('latest')
        .set(insight);
  }

  // ─── Chat ─────────────────────────────────────────────────────────────────

  Future<void> sendMessage(String meetingId, MessageModel message) async {
    await _firestore
        .collection('meetings')
        .doc(meetingId)
        .collection('messages')
        .doc(message.messageId)
        .set(message.toMap());
  }

  Stream<List<MessageModel>> getMessages(String meetingId) {
    return _firestore
        .collection('meetings')
        .doc(meetingId)
        .collection('messages')
        .orderBy('timestamp', descending: false)
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => MessageModel.fromMap(d.data())).toList());
  }
}
