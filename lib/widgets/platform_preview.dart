import 'dart:io';

import 'package:flutter/material.dart';

import '../models/channel.dart';
import '../theme.dart';

// Mirrors functions/text.js so the preview matches what actually gets posted.
const _tagCount = <Channel, int>{
  Channel.instagram: 15,
  Channel.facebook: 3,
  Channel.linkedin: 3,
  Channel.threads: 1,
  Channel.bluesky: 2,
  Channel.mastodon: 4,
  Channel.telegram: 3,
};
const _linkInText = {Channel.linkedin, Channel.threads, Channel.bluesky, Channel.mastodon, Channel.telegram};

String? hashtagFor(String keyword) {
  final words = keyword
      .replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), ' ')
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.isEmpty) return null;
  return '#${words.map((w) => w[0].toUpperCase() + w.substring(1)).join()}';
}

String previewTextFor({
  required Channel channel,
  required String text,
  required List<String> keywords,
  String? custom,
  String? link,
}) {
  if (custom != null && custom.trim().isNotEmpty) return custom.trim();
  final tail = <String>[];
  if (link != null && link.isNotEmpty && _linkInText.contains(channel)) tail.add(link);
  final tags = <String>[];
  for (final k in keywords) {
    final t = hashtagFor(k);
    if (t != null && !tags.contains(t)) tags.add(t);
    if (tags.length >= (_tagCount[channel] ?? 0)) break;
  }
  if (tags.isNotEmpty) tail.add(tags.join(' '));
  final suffix = tail.isEmpty ? '' : '\n\n${tail.join('\n')}';
  final room = channel.maxLength - suffix.length;
  var body = text.trim();
  if (room > 1 && body.length > room) body = '${body.substring(0, room - 1).trimRight()}…';
  return '$body$suffix'.trim();
}

/// A mock of how the post will look on one platform.
class PlatformPreview extends StatelessWidget {
  const PlatformPreview({
    super.key,
    required this.channel,
    required this.text,
    required this.title,
    required this.siteName,
    this.image,
  });

  final Channel channel;
  final String text;
  final String title;
  final String siteName;
  final File? image;

  @override
  Widget build(BuildContext context) {
    final over = text.length > channel.maxLength;
    final isBlog = channel == Channel.website;
    final squareImage = channel == Channel.instagram || channel == Channel.pinterest;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceHigh,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: channel.color.withAlpha(70)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.brandGradient),
                  alignment: Alignment.center,
                  child: Text(
                    siteName.isNotEmpty ? siteName[0].toUpperCase() : 'V',
                    style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(siteName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text('${channel.label} · just now', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                    ],
                  ),
                ),
                Icon(channel.icon, color: channel.color, size: 20),
              ],
            ),
          ),
          if (isBlog && title.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.25)),
            ),
          if (image != null)
            AspectRatio(
              aspectRatio: squareImage ? 1 : 16 / 9,
              child: Image.file(image!, fit: BoxFit.cover),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
            child: Text(
              text.isEmpty ? 'Your text will appear here…' : text,
              maxLines: isBlog ? 8 : 12,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(height: 1.45, color: text.isEmpty ? AppColors.muted : AppColors.text),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
            child: Row(
              children: [
                if (channel.needsImage && image == null)
                  const Text('Needs an image', style: TextStyle(color: AppColors.danger, fontSize: 12, fontWeight: FontWeight.w600)),
                const Spacer(),
                Text(
                  '${text.length} / ${channel.maxLength}',
                  style: TextStyle(fontSize: 12, color: over ? AppColors.danger : AppColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
