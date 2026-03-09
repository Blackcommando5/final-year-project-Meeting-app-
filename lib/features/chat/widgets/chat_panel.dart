import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gmeeting/core/constants/constants.dart';
import 'package:gmeeting/models/message_model.dart';
import 'package:gmeeting/providers/auth_provider.dart';
import 'package:gmeeting/providers/meeting_provider.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

class ChatPanel extends ConsumerStatefulWidget {
  final String meetingId;
  final String currentUserId;
  final String currentUserName;

  const ChatPanel({
    super.key,
    required this.meetingId,
    required this.currentUserId,
    required this.currentUserName,
  });

  @override
  ConsumerState<ChatPanel> createState() => _ChatPanelState();
}

class _ChatPanelState extends ConsumerState<ChatPanel> {
