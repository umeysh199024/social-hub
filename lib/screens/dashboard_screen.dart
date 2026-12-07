import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/channel.dart';
import '../models/post.dart';
import '../services/post_service.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'posts_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.onCreate,
    required this.onOpenPosts,
    required this.onOpenSettings,
  });

  final VoidCallback onCreate;
  final VoidCallback onOpenPosts;
  final VoidCallback onOpenSettings;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _svc = PostService.instance;
  late final Stream<List<Post>> _posts = _svc.watchPosts();
  late final Stream<Set<Channel>> _connected = _svc.watchConnected();
  String _siteName = 'Virtual Film Production';

  @override
  void initState() {
    super.initState();
    _svc.loadSite().then((site) {
      final name = (site['siteName'] as String?) ?? '';
      if (name.isNotEmpty && mounted) setState(() => _siteName = name);
    }).catchError((_) {});
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Post>>(
      stream: _posts,
      builder: (context, postSnap) {
        final posts = postSnap.data ?? const <Post>[];
        final weekAgo = DateTime.now().subtract(const Duration(days: 7));
        final scheduled = posts.where((p) => p.status == 'scheduled').toList()
          ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
        final liveThisWeek = posts
            .where((p) => (p.status == 'published' || p.status == 'partial') && p.scheduledAt.isAfter(weekAgo))
            .length;
        final attention = posts.where((p) => p.status == 'failed' || p.status == 'partial').length;
        final recent = posts.where((p) => p.status != 'scheduled').take(3).toList();

        return StreamBuilder<Set<Channel>>(
          stream: _connected,
          builder: (context, connSnap) {
            final connected = connSnap.data ?? {Channel.website};
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_greeting, style: const TextStyle(color: AppColors.muted, fontSize: 14)),
                          const SizedBox(height: 2),
                          Text(_siteName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Sign out',
                      icon: const Icon(Icons.logout, color: AppColors.muted),
                      onPressed: () => FirebaseAuth.instance.signOut(),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _Hero(onCreate: widget.onCreate),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _StatTile(icon: Icons.event_rounded, value: scheduled.length, label: 'Scheduled', color: AppColors.violet, onTap: widget.onOpenPosts),
                    const SizedBox(width: 10),
                    _StatTile(icon: Icons.rocket_launch_rounded, value: liveThisWeek, label: 'Live this week', color: AppColors.success, onTap: widget.onOpenPosts),
                    const SizedBox(width: 10),
                    _StatTile(icon: Icons.error_outline_rounded, value: attention, label: 'Need a look', color: attention > 0 ? AppColors.danger : AppColors.muted, onTap: widget.onOpenPosts),
                  ],
                ),
                SectionHeader('Your channels',
                    trailing: TextButton(onPressed: widget.onOpenSettings, child: Text('${connected.length}/${Channel.values.length} · Manage'))),
                SizedBox(
                  height: 82,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final c in Channel.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 14),
                          child: GestureDetector(
                            onTap: connected.contains(c) ? null : widget.onOpenSettings,
                            child: Column(
                              children: [
                                ChannelAvatar(channel: c, size: 52, active: connected.contains(c)),
                                const SizedBox(height: 6),
                                Text(
                                  c == Channel.website ? 'Blog' : (c == Channel.google ? 'Google' : c.label),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: connected.contains(c) ? AppColors.text : AppColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                SectionHeader('Up next', trailing: TextButton(onPressed: widget.onOpenPosts, child: const Text('See all'))),
                if (scheduled.isEmpty)
                  Panel(
                    onTap: widget.onCreate,
                    child: const Row(
                      children: [
                        Icon(Icons.calendar_month_outlined, color: AppColors.muted),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text('Nothing scheduled. Plan your week ahead: create a post and pick a time.',
                              style: TextStyle(color: AppColors.muted)),
                        ),
                      ],
                    ),
                  )
                else
                  for (final p in scheduled.take(3))
                    Padding(padding: const EdgeInsets.only(bottom: 10), child: PostCard(post: p)),
                if (recent.isNotEmpty) ...[
                  const SectionHeader('Recent'),
                  for (final p in recent)
                    Padding(padding: const EdgeInsets.only(bottom: 10), child: PostCard(post: p)),
                ],
              ],
            );
          },
        );
      },
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.onCreate});
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.brandGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: AppColors.violet.withAlpha(60), blurRadius: 30, offset: const Offset(0, 12))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -24,
            bottom: -30,
            child: Icon(Icons.movie_filter_rounded, size: 170, color: Colors.white.withAlpha(36)),
          ),
          Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('One post.\nEvery platform.',
                    style: TextStyle(fontSize: 28, height: 1.1, fontWeight: FontWeight.w900, color: Colors.white)),
                const SizedBox(height: 8),
                Text('Write once. We tailor it for each channel and publish it to your blog.',
                    style: TextStyle(color: Colors.white.withAlpha(220), height: 1.4)),
                const SizedBox(height: 18),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.bg),
                  onPressed: onCreate,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Create a post'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.icon, required this.value, required this.label, required this.color, required this.onTap});

  final IconData icon;
  final int value;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Panel(
        onTap: onTap,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 10),
            Text('$value', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          ],
        ),
      ),
    );
  }
}
