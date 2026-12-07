import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/post.dart';
import '../services/post_service.dart';
import '../models/channel.dart';
import '../theme.dart';
import '../widgets/platform_preview.dart';
import '../widgets/ui.dart';

enum _Filter { all, scheduled, live, attention }

class PostsScreen extends StatefulWidget {
  const PostsScreen({super.key});

  @override
  State<PostsScreen> createState() => _PostsScreenState();
}

class _PostsScreenState extends State<PostsScreen> {
  late final Stream<List<Post>> _stream = PostService.instance.watchPosts();
  _Filter _filter = _Filter.all;

  bool _matches(Post p) => switch (_filter) {
        _Filter.all => true,
        _Filter.scheduled => p.status == 'scheduled' || p.status == 'publishing',
        _Filter.live => p.status == 'published',
        _Filter.attention => p.status == 'failed' || p.status == 'partial',
      };

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Post>>(
      stream: _stream,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: Padding(padding: const EdgeInsets.all(24), child: Text('Could not load posts: ${snap.error}')),
          );
        }
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final all = snap.data!;
        final posts = all.where(_matches).toList();
        int count(_Filter f) {
          final saved = _filter;
          _filter = f;
          final n = all.where(_matches).length;
          _filter = saved;
          return n;
        }

        final labels = {
          _Filter.all: 'All',
          _Filter.scheduled: 'Scheduled',
          _Filter.live: 'Live',
          _Filter.attention: 'Needs attention',
        };

        return Column(
          children: [
            SizedBox(
              height: 52,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                children: [
                  for (final f in _Filter.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('${labels[f]} · ${count(f)}'),
                        selected: _filter == f,
                        showCheckmark: false,
                        selectedColor: AppColors.ember.withAlpha(60),
                        onSelected: (_) => setState(() => _filter = f),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: posts.isEmpty
                  ? const _EmptyState()
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                      itemCount: posts.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, i) => PostCard(post: posts[i]),
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.movie_filter_outlined, size: 56, color: AppColors.muted),
            SizedBox(height: 12),
            Text('Nothing here yet', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            SizedBox(height: 4),
            Text('Tap Create to make your first post.', style: TextStyle(color: AppColors.muted)),
          ],
        ),
      ),
    );
  }
}

Color resultColor(ChannelResult? r) => r == null ? AppColors.muted : (r.ok ? AppColors.success : AppColors.danger);

/// Compact post row used on the dashboard and in the posts list.
class PostCard extends StatelessWidget {
  const PostCard({super.key, required this.post});
  final Post post;

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.all(12),
      onTap: () => showPostDetails(context, post),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 68,
              height: 68,
              child: post.imageUrl != null
                  ? Image.network(post.imageUrl!, fit: BoxFit.cover)
                  : const DecoratedBox(
                      decoration: BoxDecoration(gradient: AppColors.brandGradient),
                      child: Icon(Icons.notes_rounded, color: Colors.white),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  post.title.isNotEmpty ? post.title : post.text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, height: 1.3),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.schedule, size: 13, color: AppColors.muted),
                    const SizedBox(width: 4),
                    Text(DateFormat('d MMM, h:mm a').format(post.scheduledAt),
                        style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (final c in post.channels)
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.surfaceHigh,
                          border: Border.all(color: resultColor(post.results[c]), width: 1.4),
                        ),
                        child: Icon(c.icon, size: 13, color: c.color),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusPill(status: post.status),
        ],
      ),
    );
  }
}

void showPostDetails(BuildContext context, Post post) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _PostDetailSheet(post: post),
  );
}

class _PostDetailSheet extends StatelessWidget {
  const _PostDetailSheet({required this.post});
  final Post post;

  Future<void> _run(BuildContext context, Future<void> Function() action, String done) async {
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Something went wrong: $e')));
    }
  }

  /// Google declined API access, so: copy the text, open Google, the user pastes.
  Future<void> _postToGoogle(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final blogUrl = post.results[Channel.website]?.url;
    final link = (post.link != null && post.link!.isNotEmpty) ? post.link : blogUrl;
    var text = previewTextFor(channel: Channel.google, text: post.text, keywords: post.keywords);
    if (link != null && link.isNotEmpty) text = '$text\n\n$link';
    await Clipboard.setData(ClipboardData(text: text));
    var name = 'Virtual Film Production';
    try {
      final site = await PostService.instance.loadSite();
      final n = (site['siteName'] as String?) ?? '';
      if (n.isNotEmpty) name = n;
    } catch (_) {}
    messenger.showSnackBar(const SnackBar(
      duration: Duration(seconds: 6),
      content: Text('Text copied. On Google, tap "Add update", paste, add the photo and post.'),
    ));
    final ok = await launchUrl(
      Uri.parse('https://www.google.com/search?q=${Uri.encodeComponent(name)}'),
      mode: LaunchMode.externalApplication,
    );
    if (!ok) messenger.showSnackBar(const SnackBar(content: Text('Could not open Google. The text is copied.')));
  }

  @override
  Widget build(BuildContext context) {
    final svc = PostService.instance;
    final canRetry = post.status == 'failed' || post.status == 'partial';

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .88),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(post.title.isNotEmpty ? post.title : 'Post',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                ),
                StatusPill(status: post.status),
              ],
            ),
            const SizedBox(height: 4),
            Text(DateFormat('EEEE d MMM yyyy, h:mm a').format(post.scheduledAt),
                style: const TextStyle(color: AppColors.muted)),
            if (post.imageUrl != null) ...[
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: AspectRatio(aspectRatio: 16 / 9, child: Image.network(post.imageUrl!, fit: BoxFit.cover)),
              ),
            ],
            const SizedBox(height: 14),
            Text(post.text, style: const TextStyle(height: 1.5)),
            const SectionHeader('Platforms'),
            Panel(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (final c in post.channels)
                    Builder(builder: (context) {
                      final r = post.results[c];
                      final subtitle = r == null
                          ? (post.status == 'scheduled' ? 'Waiting' : 'Sending…')
                          : r.ok
                              ? (r.url ?? 'Posted')
                              : (r.error ?? 'Failed');
                      return ListTile(
                        leading: ChannelAvatar(channel: c, size: 38),
                        title: Text(c.label, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(subtitle,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: r != null && !r.ok ? AppColors.danger : AppColors.muted)),
                        trailing: Icon(
                          r == null ? Icons.hourglass_empty : (r.ok ? Icons.check_circle : Icons.error),
                          color: resultColor(r),
                        ),
                        onTap: r?.url == null
                            ? null
                            : () {
                                Clipboard.setData(ClipboardData(text: r!.url!));
                                ScaffoldMessenger.of(context)
                                    .showSnackBar(const SnackBar(content: Text('Link copied')));
                              },
                      );
                    }),
                ],
              ),
            ),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: () => _postToGoogle(context),
              icon: Icon(Channel.google.icon, color: Channel.google.color),
              label: const Text('Post to Google (copy & open)'),
            ),
            const SizedBox(height: 10),
            if (canRetry)
              GradientButton(
                icon: Icons.refresh,
                label: 'Retry failed platforms',
                onPressed: () => _run(context, () => svc.retry(post), 'Retrying the failed platforms…'),
              ),
            if (post.status == 'scheduled') ...[
              GradientButton(
                icon: Icons.send_rounded,
                label: 'Publish now',
                onPressed: () => _run(context, () => svc.retry(post), 'Publishing now…'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => _run(context, () => svc.delete(post), 'Post cancelled'),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Cancel this post'),
              ),
            ],
            if (post.status != 'scheduled' && post.status != 'publishing') ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => _run(context, () => svc.delete(post), 'Removed from the list'),
                child: const Text('Remove from list (stays on the platforms)',
                    style: TextStyle(color: AppColors.muted)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
