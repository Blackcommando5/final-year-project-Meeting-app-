import 'dart:async';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gmeeting/core/constants/constants.dart';
import 'package:gmeeting/core/utils/utils.dart';
import 'package:gmeeting/features/chat/widgets/chat_panel.dart';
import 'package:gmeeting/features/meeting/screens/meeting_summary_screen.dart';
import 'package:gmeeting/features/meeting/widgets/live_insights_panel.dart';
import 'package:gmeeting/features/meeting/widgets/subtitle_overlay.dart';
import 'package:gmeeting/providers/auth_provider.dart';
import 'package:gmeeting/providers/meeting_provider.dart';
import 'package:gmeeting/services/firestore_service.dart';
import 'package:gmeeting/services/nvidia_ai_service.dart';
import 'package:gmeeting/services/transcript_collector.dart';
import 'package:permission_handler/permission_handler.dart';

class MeetingScreen extends ConsumerStatefulWidget {
  final String meetingId;
  const MeetingScreen({super.key, required this.meetingId});

  @override
  ConsumerState<MeetingScreen> createState() => _MeetingScreenState();
}

class _MeetingScreenState extends ConsumerState<MeetingScreen> {
  RtcEngine? _engine;
  bool _isInitialized = false;
  bool _isMicMuted = false;
  bool _isCameraOff = false;
  bool _showControls = true;
  bool _isEndingCall = false;
  bool _isCaptionsOn = false;
  bool _showInsights = false;
  final List<int> _remoteUids = [];
  final TranscriptCollector _transcript = TranscriptCollector();
  final NvidiaAiService _nvidiaAi = NvidiaAiService();
  final FirestoreService _firestoreService = FirestoreService();
  Timer? _hideControlsTimer;
  Timer? _durationTimer;
  Timer? _insightTimer;
  int _secondsElapsed = 0;
  int _lastInsightEntryCount = 0;
  String? _lastSummary;
  bool _isGeneratingInsight = false;

  @override
  void initState() {
    super.initState();
    _initAgora();
    _startDurationTimer();
    // Set current user's name for transcript speaker labels
    final userData = ref.read(currentUserDataProvider).asData?.value;
    if (userData != null) {
      _transcript.setSpeakerName(0, userData.name);
    }
  }

  void _startDurationTimer() {
    _durationTimer =
        Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _secondsElapsed++);
    });
  }

  String get _formattedDuration {
    final h = _secondsElapsed ~/ 3600;
    final m = (_secondsElapsed % 3600) ~/ 60;
    final s = _secondsElapsed % 60;
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  Future<void> _initAgora() async {
    await [Permission.camera, Permission.microphone].request();

    if (AppConstants.agoraAppId == 'YOUR_AGORA_APP_ID') {
      if (mounted) {
        showSnackBar(context,
            '⚠️ Set your Agora App ID in constants.dart to enable video.');
      }
    }

    final engine = createAgoraRtcEngine();
    _engine = engine;

    await engine.initialize(RtcEngineContext(
      appId: AppConstants.agoraAppId,
    ));

    // Allow mic sharing with speech recognition
    await engine.setAudioProfile(
      profile: AudioProfileType.audioProfileDefault,
      scenario: AudioScenarioType.audioScenarioChatroom,
    );

    engine.registerEventHandler(RtcEngineEventHandler(
      onJoinChannelSuccess: (connection, elapsed) {
        if (mounted) setState(() => _isInitialized = true);
      },
      onUserJoined: (connection, remoteUid, elapsed) {
        if (mounted) setState(() => _remoteUids.add(remoteUid));
      },
      onUserOffline: (connection, remoteUid, reason) {
        if (mounted) setState(() => _remoteUids.remove(remoteUid));
      },
      onLeaveChannel: (connection, stats) {
        if (mounted) setState(() => _remoteUids.clear());
      },
      onError: (err, msg) {
        if (mounted) showSnackBar(context, 'Agora error: $msg');
      },
    ));

    await engine.enableVideo();
    await engine.startPreview();

    await engine.joinChannel(
      token: '',
      channelId: widget.meetingId,
      uid: 0,
      options: const ChannelMediaOptions(
        channelProfile: ChannelProfileType.channelProfileCommunication,
        clientRoleType: ClientRoleType.clientRoleBroadcaster,
        publishCameraTrack: true,
        publishMicrophoneTrack: true,
        autoSubscribeAudio: true,
        autoSubscribeVideo: true,
      ),
    );

    if (mounted) {
      setState(() => _isInitialized = true);
      _scheduleHideControls();
    }
  }

  void _scheduleHideControls() {
    _hideControlsTimer?.cancel();
    _hideControlsTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _showControls = false);
    });
  }

  void _onTapScreen() {
    setState(() => _showControls = true);
    _scheduleHideControls();
  }

  Future<void> _toggleMic() async {
    setState(() => _isMicMuted = !_isMicMuted);
    await _engine?.muteLocalAudioStream(_isMicMuted);
  }

  Future<void> _toggleCamera() async {
    setState(() => _isCameraOff = !_isCameraOff);
    await _engine?.muteLocalVideoStream(_isCameraOff);
  }

  Future<void> _switchCamera() async {
    await _engine?.switchCamera();
  }

  void _toggleCaptions() {
    setState(() => _isCaptionsOn = !_isCaptionsOn);
    if (_isCaptionsOn) {
      _startInsightTimer();
    } else {
      _insightTimer?.cancel();
    }
  }

  void _toggleInsights() {
    setState(() => _showInsights = !_showInsights);
  }

  /// Start periodic live insight generation (every 60 seconds).
  void _startInsightTimer() {
    _insightTimer?.cancel();
    _insightTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      _generateLiveInsight();
    });
  }

  /// Generate a live insight from current transcript and push to Firestore.
  Future<void> _generateLiveInsight() async {
    if (_isGeneratingInsight) return;
    if (!_transcript.hasContent) return;
    if (_transcript.entryCount <= _lastInsightEntryCount) return;

    _isGeneratingInsight = true;
    _lastInsightEntryCount = _transcript.entryCount;

    try {
      final insight = await _nvidiaAi.generateLiveInsight(
        meetingId: widget.meetingId,
        recentTranscript: _transcript.buildFullTranscript(),
        speakers: _transcript.speakers,
        elapsedSeconds: _secondsElapsed,
        previousSummary: _lastSummary,
      );

      _lastSummary = insight.liveSummary;

      await _firestoreService.saveLiveInsight(
        widget.meetingId,
        insight.toMap(),
      );
    } catch (_) {}

    _isGeneratingInsight = false;
  }

  Future<void> _endCall() async {
    if (_isEndingCall) return;
    setState(() => _isEndingCall = true);

    // Stop captions if running
    setState(() => _isCaptionsOn = false);

    try {
      await _engine?.leaveChannel();
      await _engine?.release();
    } catch (_) {}

    final uid = ref.read(currentUserIdProvider);
    if (uid != null) {
      await ref.read(meetingServiceProvider).endMeeting(widget.meetingId);
    }

    if (!mounted) return;

    // Navigate to AI summary if there's transcript content
    if (_transcript.hasContent) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => MeetingSummaryScreen(
            meetingId: widget.meetingId,
            transcript: _transcript,
            durationSeconds: _secondsElapsed,
          ),
        ),
      );
    } else {
      context.go('/home');
    }
  }

  void _copyMeetingCode() {
    Clipboard.setData(ClipboardData(text: widget.meetingId));
    showSnackBar(context, 'Meeting code copied!');
  }

  void _openChat() {
    final userData = ref.read(currentUserDataProvider).asData?.value;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ChatPanel(
        meetingId: widget.meetingId,
        currentUserId: ref.read(currentUserIdProvider) ?? '',
        currentUserName: userData?.name ?? 'Guest',
      ),
    );
  }

  void _showParticipants() {
    final participants = [
      ref.read(currentUserIdProvider) ?? '',
      ..._remoteUids.map((uid) => 'User $uid'),
    ];
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.meetingCard,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => _ParticipantsSheet(participants: participants),
    );
  }

  @override
  void dispose() {
    _hideControlsTimer?.cancel();
    _durationTimer?.cancel();
    _insightTimer?.cancel();
    try {
      _engine?.leaveChannel();
      _engine?.release();
    } catch (_) {}
    super.dispose();
  }

  // ─── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.meetingBg,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _onTapScreen,
        child: Stack(
          children: [
            // ── Video area ────────────────────────────────────────────────
            if (_isInitialized) _buildVideoArea() else _buildLoading(),

            // ── Subtitles ──────────────────────────────────────────────────
            SubtitleOverlay(
              isEnabled: _isCaptionsOn,
              engine: _engine,
              transcript: _transcript,
            ),

            // ── Top bar ───────────────────────────────────────────────────
            AnimatedOpacity(
              opacity: _showControls ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 300),
              child: _TopBar(
                meetingId: widget.meetingId,
                duration: _formattedDuration,
                participantCount: 1 + _remoteUids.length,
                isCaptionsOn: _isCaptionsOn,
                onCopy: _copyMeetingCode,
              ),
            ),

            // ── Live Insights Panel ──────────────────────────────────────
            if (_showInsights)
              Positioned(
                left: 0,
                right: 0,
                bottom: 100,
                child: LiveInsightsPanel(
                  meetingId: widget.meetingId,
                  onClose: _toggleInsights,
                ),
              ),

            // ── Controls ──────────────────────────────────────────────────
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: AnimatedOpacity(
                opacity: _showControls ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 300),
                child: _ControlsBar(
                  isMicMuted: _isMicMuted,
                  isCameraOff: _isCameraOff,
                  isCaptionsOn: _isCaptionsOn,
                  isInsightsOn: _showInsights,
                  isEnding: _isEndingCall,
                  onToggleMic: _toggleMic,
                  onToggleCamera: _toggleCamera,
                  onSwitchCamera: _switchCamera,
                  onToggleCaptions: _toggleCaptions,
                  onInsights: _toggleInsights,
                  onChat: _openChat,
                  onParticipants: _showParticipants,
                  onEndCall: _endCall,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoading() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: Colors.white),
          SizedBox(height: 16),
          Text('Joining meeting…',
              style: TextStyle(color: Colors.white70, fontSize: 14)),
        ],
      ),
    );
  }

  Widget _buildVideoArea() {
    final totalParticipants = 1 + _remoteUids.length;

    if (_remoteUids.isEmpty) {
      return _buildLocalView(fullScreen: true);
    }

    if (totalParticipants == 2) {
      // 1v1 — main remote + floating local
      return Stack(
        children: [
          _buildRemoteView(_remoteUids.first),
          Positioned(
            right: 16,
            bottom: 130,
            child: _buildFloatingLocal(),
          ),
        ],
      );
    }

    // 3+ participants — grid layout
    final allUids = [0, ..._remoteUids]; // 0 = local
    return Padding(
      padding: const EdgeInsets.only(top: 80, bottom: 110),
      child: GridView.builder(
        padding: const EdgeInsets.all(4),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: totalParticipants <= 4 ? 2 : 3,
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
          childAspectRatio: totalParticipants <= 4 ? 0.75 : 0.65,
        ),
        itemCount: allUids.length,
        itemBuilder: (_, i) {
          if (allUids[i] == 0) {
            return ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: _buildLocalView(fullScreen: false),
            );
          }
          return ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: _buildRemoteView(allUids[i]),
          );
        },
      ),
    );
  }

  Widget _buildFloatingLocal() {
    return GestureDetector(
      onTap: _onTapScreen,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        width: 110,
        height: 150,
        decoration: BoxDecoration(
          border: Border.all(color: Colors.white24, width: 1.5),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.3),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: _buildLocalView(fullScreen: false),
        ),
      ),
    );
  }

  Widget _buildLocalView({required bool fullScreen}) {
    if (_isCameraOff) {
      return Container(
        color: AppColors.meetingCard,
        child: const Center(
          child: Icon(Icons.videocam_off, color: Colors.white54, size: 36),
        ),
      );
    }
    return AgoraVideoView(
      controller: VideoViewController(
        rtcEngine: _engine!,
        canvas: const VideoCanvas(uid: 0),
      ),
    );
  }

  Widget _buildRemoteView(int uid) {
    return AgoraVideoView(
      controller: VideoViewController.remote(
        rtcEngine: _engine!,
        canvas: VideoCanvas(uid: uid),
        connection: RtcConnection(channelId: widget.meetingId),
      ),
    );
  }
}

// ─── Sub-widgets ─────────────────────────────────────────────────────────────

class _TopBar extends StatelessWidget {
  final String meetingId;
  final String duration;
  final int participantCount;
  final bool isCaptionsOn;
  final VoidCallback onCopy;

  const _TopBar({
    required this.meetingId,
    required this.duration,
    required this.participantCount,
    required this.isCaptionsOn,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xCC000000), Colors.transparent],
        ),
      ),
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 8,
        left: 16,
        right: 16,
        bottom: 24,
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: onCopy,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.link, color: Colors.white70, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    meetingId,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.copy, color: Colors.white54, size: 12),
                ],
              ),
            ),
          ),
          // Participant count
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.people, color: Colors.white70, size: 14),
                const SizedBox(width: 4),
                Text('$participantCount',
                    style: const TextStyle(
                        color: Colors.white, fontSize: 12)),
              ],
            ),
          ),
          // CC indicator
          if (isCaptionsOn)
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text('CC',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600)),
            ),
          // Duration
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.black38,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              duration,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontFamily: 'monospace'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ControlsBar extends StatelessWidget {
  final bool isMicMuted;
  final bool isCameraOff;
  final bool isCaptionsOn;
  final bool isInsightsOn;
  final bool isEnding;
  final VoidCallback onToggleMic;
  final VoidCallback onToggleCamera;
  final VoidCallback onSwitchCamera;
  final VoidCallback onToggleCaptions;
  final VoidCallback onInsights;
  final VoidCallback onChat;
  final VoidCallback onParticipants;
  final VoidCallback onEndCall;

  const _ControlsBar({
    required this.isMicMuted,
    required this.isCameraOff,
    required this.isCaptionsOn,
    required this.isInsightsOn,
    required this.isEnding,
    required this.onToggleMic,
    required this.onToggleCamera,
    required this.onSwitchCamera,
    required this.onToggleCaptions,
    required this.onInsights,
    required this.onChat,
    required this.onParticipants,
    required this.onEndCall,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [Color(0xCC000000), Colors.transparent],
        ),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).padding.bottom + 16,
        left: 8,
        right: 8,
        top: 32,
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: 4),
            _ControlButton(
              icon: isMicMuted ? Icons.mic_off : Icons.mic,
              label: isMicMuted ? 'Unmute' : 'Mute',
              isActive: isMicMuted,
              onTap: onToggleMic,
            ),
            _ControlButton(
              icon: isCameraOff ? Icons.videocam_off : Icons.videocam,
              label: isCameraOff ? 'Video' : 'Video',
              isActive: isCameraOff,
              onTap: onToggleCamera,
            ),
            _ControlButton(
              icon: Icons.flip_camera_android,
              label: 'Flip',
              onTap: onSwitchCamera,
            ),
            _ControlButton(
              icon: isCaptionsOn ? Icons.closed_caption : Icons.closed_caption_off,
              label: isCaptionsOn ? 'CC On' : 'CC Off',
              isActive: isCaptionsOn,
              onTap: onToggleCaptions,
            ),
            _ControlButton(
              icon: Icons.auto_awesome,
              label: isInsightsOn ? 'AI On' : 'AI',
              isActive: isInsightsOn,
              onTap: onInsights,
            ),
            _ControlButton(
              icon: Icons.chat_bubble_outline,
              label: 'Chat',
              onTap: onChat,
            ),
            _ControlButton(
              icon: Icons.people_outline,
              label: 'People',
              onTap: onParticipants,
            ),
            _EndCallButton(isLoading: isEnding, onTap: onEndCall),
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }
}

class _ControlButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isActive;

  const _ControlButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isActive = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: isActive
                    ? Colors.white.withValues(alpha: 0.9)
                    : AppColors.meetingControl,
                shape: BoxShape.circle,
              ),
              child: Icon(icon,
                  color: isActive ? AppColors.error : Colors.white, size: 20),
            ),
            const SizedBox(height: 4),
            Text(label,
                style: const TextStyle(color: Colors.white70, fontSize: 10)),
          ],
        ),
      ),
    );
  }
}

class _EndCallButton extends StatelessWidget {
  final VoidCallback onTap;
  final bool isLoading;

  const _EndCallButton({required this.onTap, this.isLoading = false});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isLoading ? null : onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: AppColors.endCall,
                shape: BoxShape.circle,
              ),
              child: isLoading
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.call_end, color: Colors.white, size: 20),
            ),
            const SizedBox(height: 4),
            const Text('End',
                style: TextStyle(color: Colors.white70, fontSize: 10)),
          ],
        ),
      ),
    );
  }
}

class _ParticipantsSheet extends StatelessWidget {
  final List<String> participants;
  const _ParticipantsSheet({required this.participants});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).padding.bottom + 16,
          top: 16,
          left: 16,
          right: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Participants (${participants.length})',
            style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          ...participants.map((p) => ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.primary,
                  child:
                      Icon(Icons.person, color: Colors.white, size: 18),
                ),
                title: Text(p,
                    style: const TextStyle(
                        color: Colors.white, fontSize: 13)),
                contentPadding: EdgeInsets.zero,
                dense: true,
              )),
        ],
      ),
    );
  }
}
