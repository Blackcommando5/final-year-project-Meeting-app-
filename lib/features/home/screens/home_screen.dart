import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gmeeting/core/constants/constants.dart';
import 'package:gmeeting/core/utils/utils.dart';
import 'package:gmeeting/models/meeting_model.dart';
import 'package:gmeeting/providers/auth_provider.dart';
import 'package:gmeeting/providers/meeting_provider.dart';
import 'package:intl/intl.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with SingleTickerProviderStateMixin {
  bool _isCreating = false;
  late AnimationController _animCtrl;
  late Animation<double> _fadeIn;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600));
    _fadeIn = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut);
    _animCtrl.forward();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Future<void> _createMeeting() async {
    final uid = ref.read(currentUserIdProvider);
    if (uid == null) return;
    setState(() => _isCreating = true);
    HapticFeedback.lightImpact();

    final meeting =
        await ref.read(meetingServiceProvider).createMeeting(uid);

    if (mounted) {
      setState(() => _isCreating = false);
      if (meeting != null) {
        context.push('/meeting/${meeting.meetingId}');
      } else {
        showSnackBar(context, 'Failed to create meeting. Try again.');
      }
    }
  }

  void _showJoinDialog() {
    final ctrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: AppColors.divider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              const Text('Join a meeting',
                  style: TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 16),
              TextField(
                controller: ctrl,
                autofocus: true,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  hintText: 'Enter meeting code',
                  prefixIcon: const Icon(Icons.link),
                  filled: true,
                  fillColor: AppColors.surfaceVariant,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
                onSubmitted: (_) => _joinWithCode(ctrl.text.trim(), ctx),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: () => _joinWithCode(ctrl.text.trim(), ctx),
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Join meeting',
                      style: TextStyle(fontSize: 15)),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _joinWithCode(String code, BuildContext sheetCtx) async {
    if (code.isEmpty) return;
    final uid = ref.read(currentUserIdProvider);
    if (uid == null) return;

    Navigator.pop(sheetCtx);

    code = code.toUpperCase().trim();
    final noDash = code.replaceAll('-', '');
    if (noDash.length == 10 && !code.contains('-')) {
      code =
          '${noDash.substring(0, 3)}-${noDash.substring(3, 7)}-${noDash.substring(7, 10)}';
    }

    final joined =
        await ref.read(meetingServiceProvider).joinMeeting(code, uid);

    if (mounted) {
      if (joined) {
        context.push('/meeting/$code');
      } else {
        showSnackBar(
            context, 'Meeting not found. Check the code and try again.');
      }
    }
  }

  Future<void> _signOut() async {
    await ref.read(authServiceProvider).signOut();
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(currentUserDataProvider);
    final historyAsync = ref.watch(meetingHistoryProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeIn,
          child: RefreshIndicator(
            onRefresh: () async => ref.invalidate(meetingHistoryProvider),
            child: CustomScrollView(
              slivers: [
                // ── App bar ──────────────────────────────────
                SliverToBoxAdapter(child: _buildAppBar(userAsync)),

                // ── Greeting ─────────────────────────────────
                SliverToBoxAdapter(child: _buildGreeting(userAsync)),

                // ── Quick actions ────────────────────────────
                SliverToBoxAdapter(child: _buildQuickActions()),

                // ── Recent meetings ──────────────────────────
                SliverToBoxAdapter(
                    child: _buildHistoryHeader(historyAsync)),

                historyAsync.when(
                  data: (meetings) => meetings.isEmpty
                      ? const SliverToBoxAdapter(child: _EmptyHistory())
                      : SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (ctx, i) =>
                                _MeetingHistoryCard(meeting: meetings[i]),
                            childCount: meetings.length,
                          ),
                        ),
                  loading: () => const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ),
                  error: (_, __) =>
                      const SliverToBoxAdapter(child: SizedBox()),
                ),
                const SliverPadding(padding: EdgeInsets.only(bottom: 40)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAppBar(AsyncValue userAsync) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 12, 0),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(10),
            ),
            child:
                const Icon(Icons.videocam, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 10),
          const Text(
            AppConstants.appName,
            style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 20,
                color: AppColors.primary),
          ),
          const Spacer(),
          userAsync.when(
            data: (user) => PopupMenuButton<String>(
              offset: const Offset(0, 48),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.primary,
                  backgroundImage: user?.profilePic.isNotEmpty == true
                      ? NetworkImage(user!.profilePic)
                      : null,
                  child: user?.profilePic.isEmpty != false
                      ? Text(
                          (user?.name.isNotEmpty == true
                                  ? user!.name[0]
                                  : '?')
                              .toUpperCase(),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w600),
                        )
                      : null,
                ),
              ),
              itemBuilder: (_) => [
                PopupMenuItem(
                  enabled: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user?.name ?? '',
                          style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppColors.onSurface)),
                      Text(user?.email ?? '',
                          style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'history',
                  child: Row(children: [
                    Icon(Icons.history, size: 18),
                    SizedBox(width: 10),
                    Text('Meeting history'),
                  ]),
                ),
                const PopupMenuItem(
                  value: 'signout',
                  child: Row(children: [
                    Icon(Icons.logout, size: 18, color: AppColors.error),
                    SizedBox(width: 10),
                    Text('Sign out',
                        style: TextStyle(color: AppColors.error)),
                  ]),
                ),
              ],
              onSelected: (v) {
                if (v == 'signout') _signOut();
                if (v == 'history') context.push('/history');
              },
            ),
            loading: () => const Padding(
              padding: EdgeInsets.all(8),
              child: CircleAvatar(
                  radius: 18, backgroundColor: AppColors.divider),
            ),
            error: (_, __) => const SizedBox(),
          ),
        ],
      ),
    );
  }

  Widget _buildGreeting(AsyncValue userAsync) {
    final firstName = userAsync.asData?.value?.name.split(' ').first ?? '';

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            firstName.isNotEmpty ? '$_greeting, $firstName' : _greeting,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: AppColors.onSurface,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Start or join a video meeting instantly',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      child: Row(
        children: [
          Expanded(
            child: _QuickActionCard(
              gradient: AppColors.primaryGradient,
              icon: Icons.videocam,
              label: 'New meeting',
              isLoading: _isCreating,
              onTap: _createMeeting,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _QuickActionCard(
              gradient: const LinearGradient(
                colors: [Color(0xFF34A853), Color(0xFF57BB6D)],
              ),
              icon: Icons.keyboard,
              label: 'Join meeting',
              onTap: _showJoinDialog,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryHeader(AsyncValue<List<MeetingModel>> historyAsync) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            'Recent meetings',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.onSurface,
            ),
          ),
          if (historyAsync.asData?.value.isNotEmpty == true)
            GestureDetector(
              onTap: () => context.push('/history'),
              child: const Text(
                'View all',
                style: TextStyle(
                    color: AppColors.primary, fontWeight: FontWeight.w500),
              ),
            ),
        ],
      ),
    );
  }
}

// ─── Quick action card ──────────────────────────────────────────────────────

class _QuickActionCard extends StatelessWidget {
  final LinearGradient gradient;
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool isLoading;

  const _QuickActionCard({
    required this.gradient,
    required this.icon,
    required this.label,
    this.onTap,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: isLoading ? null : onTap,
        child: Container(
          height: 120,
          decoration: BoxDecoration(gradient: gradient),
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: isLoading
                    ? const Padding(
                        padding: EdgeInsets.all(10),
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : Icon(icon, color: Colors.white, size: 22),
              ),
              Text(label,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Meeting history card ───────────────────────────────────────────────────

class _MeetingHistoryCard extends StatelessWidget {
  final MeetingModel meeting;
  const _MeetingHistoryCard({required this.meeting});

  @override
  Widget build(BuildContext context) {
    final dateStr =
        DateFormat('MMM d, y · h:mm a').format(meeting.createdAt);
    final hasSummary = meeting.summary != null;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: AppShadows.card,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              Clipboard.setData(ClipboardData(text: meeting.meetingId));
              HapticFeedback.lightImpact();
              showSnackBar(context, 'Meeting code copied!');
            },
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: meeting.isActive
                          ? AppColors.primary.withValues(alpha: 0.1)
                          : AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.videocam,
                      size: 22,
                      color: meeting.isActive
                          ? AppColors.primary
                          : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              meeting.meetingId,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                fontFamily: 'monospace',
                              ),
                            ),
                            const SizedBox(width: 6),
                            if (meeting.isActive)
                              _Badge('Active', AppColors.secondary),
                            if (hasSummary)
                              _Badge('AI Summary', AppColors.primary),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '$dateStr · ${meeting.participants.length} participant${meeting.participants.length == 1 ? '' : 's'}',
                          style: const TextStyle(
                              color: AppColors.textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.copy,
                      size: 16, color: AppColors.textTertiary),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String text;
  final Color color;
  const _Badge(this.text, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(
            color: color, fontSize: 9, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.video_call_outlined,
                size: 36, color: AppColors.textTertiary),
          ),
          const SizedBox(height: 16),
          const Text(
            'No recent meetings',
            style: TextStyle(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
                fontSize: 15),
          ),
          const SizedBox(height: 4),
          const Text(
            'Start or join a meeting to see it here',
            style:
                TextStyle(color: AppColors.textTertiary, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
