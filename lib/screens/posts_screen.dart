import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/channel.dart';
import '../models/post.dart';
import '../services/post_service.dart';

class PostsScreen extends StatefulWidget {
  const PostsScreen({super.key});

  @override
  State<PostsScreen> createState() => _PostsScreenState();
}

class _PostsScreenState extends State<PostsScreen> {
  late final Stream<List<Post>> _stream = PostService.instance.watchPosts();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Post>>(
      stream: _stream,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Could not load posts: ${snap.error}')));
        }
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final posts = snap.data!;
        if (posts.isEmpty) {
          return const Center(child: Text('No posts yet. Write one in the New post tab.'));
        }
        return ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: posts.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, i) => _PostCard(post: posts[i]),
        );
      },
    );
  }
}

Color _resultColor(BuildContext context, ChannelResult? r) {
  final scheme = Theme.of(context).colorScheme;
  if (r == null) return scheme.outline;
  return r.ok ? Colors.green : scheme.error;
}

class _PostCard extends StatelessWidget {
  const _PostCard({required this.post});
  final Post post;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (_) => _PostDetailSheet(post: post),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: post.imageUrl != null
                      ? Image.network(post.imageUrl!, fit: BoxFit.cover)
                      : ColoredBox(
                          color: theme.colorScheme.surfaceContainerHighest,
                          child: const Icon(Icons.notes),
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
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(DateFormat('d MMM, h:mm a').format(post.scheduledAt), style: theme.textTheme.bodySmall),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final c in post.channels)
                          Icon(c.icon, size: 16, color: _resultColor(context, post.results[c])),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusChip(status: post.status),
            ],
          ),
        ),
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      'scheduled' => ('Scheduled', Colors.blue),
      'publishing' => ('Sending…', Colors.amber.shade800),
      'published' => ('Live', Colors.green),
      'partial' => ('Partly sent', Colors.orange),
      'failed' => ('Failed', Theme.of(context).colorScheme.error),
      _ => (status, Colors.grey),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withAlpha(36), borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12)),
    );
  }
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final svc = PostService.instance;
    final canRetry = post.status == 'failed' || post.status == 'partial';

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .85),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            Row(
              children: [
                Expanded(child: Text(post.title.isNotEmpty ? post.title : 'Post', style: theme.textTheme.titleLarge)),
                StatusChip(status: post.status),
              ],
            ),
            const SizedBox(height: 4),
            Text(DateFormat('EEE d MMM yyyy, h:mm a').format(post.scheduledAt), style: theme.textTheme.bodySmall),
            if (post.imageUrl != null) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(post.imageUrl!, height: 180, width: double.infinity, fit: BoxFit.cover),
              ),
            ],
            const SizedBox(height: 12),
            Text(post.text),
            const SizedBox(height: 16),
            Text('Platforms', style: theme.textTheme.titleMedium),
            for (final c in post.channels)
              Builder(builder: (context) {
                final r = post.results[c];
                final subtitle = r == null
                    ? (post.status == 'scheduled' ? 'Waiting' : 'Sending…')
                    : r.ok
                        ? (r.url ?? 'Posted')
                        : (r.error ?? 'Failed');
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(c.icon),
                  title: Text(c.label),
                  subtitle: Text(subtitle, maxLines: 4, overflow: TextOverflow.ellipsis),
                  trailing: Icon(
                    r == null ? Icons.hourglass_empty : (r.ok ? Icons.check_circle : Icons.error),
                    color: _resultColor(context, r),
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
            const SizedBox(height: 16),
            if (canRetry)
              FilledButton.icon(
                onPressed: () => _run(context, () => svc.retry(post), 'Retrying the failed platforms…'),
                icon: const Icon(Icons.refresh),
                label: const Text('Retry failed platforms'),
              ),
            if (post.status == 'scheduled') ...[
              FilledButton.icon(
                onPressed: () => _run(context, () => svc.retry(post), 'Publishing now…'),
                icon: const Icon(Icons.send),
                label: const Text('Publish now'),
              ),
              const SizedBox(height: 8),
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
                child: const Text('Remove from list (stays on the platforms)'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
