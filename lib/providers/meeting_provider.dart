import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gmeeting/models/meeting_model.dart';
import 'package:gmeeting/models/message_model.dart';
import 'package:gmeeting/providers/auth_provider.dart';
import 'package:gmeeting/services/meeting_service.dart';

final meetingServiceProvider =
    Provider<MeetingService>((ref) => MeetingService());

/// Streams the meeting history for the current user.
final meetingHistoryProvider = StreamProvider<List<MeetingModel>>((ref) {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return Stream.value([]);
  return ref.watch(firestoreServiceProvider).getMeetingHistory(uid);
});

/// Streams chat messages for a given meeting ID.
final meetingChatProvider =
    StreamProvider.family<List<MessageModel>, String>((ref, meetingId) {
  return ref.watch(firestoreServiceProvider).getMessages(meetingId);
});
