import 'package:cloud_firestore/cloud_firestore.dart';

import 'channel.dart';

class ChannelResult {
  const ChannelResult({required this.ok, this.url, this.error});

  factory ChannelResult.fromMap(Map<dynamic, dynamic> m) => ChannelResult(
        ok: m['ok'] == true,
        url: m['url'] as String?,
        error: m['error'] as String?,
      );

  final bool ok;
  final String? url;
  final String? error;
}

class Post {
  Post({
    required this.id,
    required this.title,
    required this.text,
    required this.channels,
    required this.status,
    required this.scheduledAt,
    this.imageUrl,
    this.link,
    this.keywords = const [],
    this.results = const {},
  });

  factory Post.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};

    final results = <Channel, ChannelResult>{};
    final rawResults = d['results'];
    if (rawResults is Map) {
      rawResults.forEach((key, value) {
        final c = Channel.fromName(key.toString());
        if (c != null && value is Map) results[c] = ChannelResult.fromMap(value);
      });
    }

    final channels = <Channel>[];
    for (final n in (d['channels'] as List?) ?? const []) {
      final c = Channel.fromName(n.toString());
      if (c != null) channels.add(c);
    }

    return Post(
      id: doc.id,
      title: (d['title'] as String?) ?? '',
      text: (d['text'] as String?) ?? '',
      channels: channels,
      status: (d['status'] as String?) ?? 'scheduled',
      scheduledAt: (d['scheduledAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      imageUrl: d['imageUrl'] as String?,
      link: d['link'] as String?,
      keywords: ((d['keywords'] as List?) ?? const []).map((e) => e.toString()).toList(),
      results: results,
    );
  }

  final String id;
  final String title;
  final String text;
  final List<Channel> channels;

  /// scheduled · publishing · published · partial · failed
  final String status;
  final DateTime scheduledAt;
  final String? imageUrl;
  final String? link;
  final List<String> keywords;
  final Map<Channel, ChannelResult> results;
}
