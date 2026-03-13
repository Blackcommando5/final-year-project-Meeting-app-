import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gmeeting/models/meeting_model.dart';
import 'package:gmeeting/models/message_model.dart';
import 'package:gmeeting/providers/auth_provider.dart';
import 'package:gmeeting/services/meeting_service.dart';

final meetingServiceProvider =
    Provider<MeetingService>((ref) => MeetingService());

/// Streams the meeting history for the current user.
