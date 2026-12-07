import 'package:flutter/material.dart';

/// Live Google-search checklist for the blog article version of a post.
class SeoPanel extends StatelessWidget {
  const SeoPanel({
    super.key,
    required this.title,
    required this.body,
    required this.keywords,
    required this.hasImage,
    required this.descriptionController,
    required this.siteHost,
  });

  final String title;
  final String body;
  final List<String> keywords;
  final bool hasImage;
  final TextEditingController descriptionController;
  final String siteHost;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final description = descriptionController.text.trim();
    final mainKeyword = keywords.isNotEmpty ? keywords.first.toLowerCase() : null;
    final words = body.trim().isEmpty ? 0 : body.trim().split(RegExp(r'\s+')).length;
    final firstPara = body.trim().split(RegExp(r'\n\s*\n')).first.toLowerCase();

    final checks = <(bool, String)>[
      (title.length >= 30 && title.length <= 60, 'Title is 30–60 characters (now ${title.length})'),
      (mainKeyword != null && title.toLowerCase().contains(mainKeyword),
          mainKeyword == null ? 'Add a main keyword above' : 'Title contains “${keywords.first}”'),
      (description.length >= 70 && description.length <= 160,
          'Search description is 70–160 characters (now ${description.length})'),
      (words >= 300, 'Article has 300+ words (now $words)'),
      (mainKeyword != null && firstPara.contains(mainKeyword), 'Main keyword appears in the first paragraph'),
      (hasImage, 'Has an image'),
    ];
    final passed = checks.where((c) => c.$1).length;
    final score = passed / checks.length;
    final scoreColor = score >= .8
        ? Colors.green
        : score >= .5
            ? Colors.orange
            : theme.colorScheme.error;

    final previewTitle = title.isEmpty ? 'Your article title' : title;
    final previewDesc = description.isNotEmpty
        ? description
        : (body.isEmpty ? 'Your search description shows here.' : body.replaceAll('\n', ' '));

    return Card(
      margin: const EdgeInsets.only(top: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.travel_explore),
                const SizedBox(width: 8),
                Expanded(child: Text('Google search (SEO)', style: theme.textTheme.titleMedium)),
                Text('$passed/${checks.length}', style: theme.textTheme.titleMedium?.copyWith(color: scoreColor)),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(value: score, color: scoreColor, minHeight: 6, borderRadius: BorderRadius.circular(3)),
            const SizedBox(height: 16),
            TextField(
              controller: descriptionController,
              minLines: 2,
              maxLines: 4,
              maxLength: 160,
              decoration: const InputDecoration(
                labelText: 'Search description',
                helperText: 'The two lines Google shows under your title',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            for (final c in checks)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Icon(c.$1 ? Icons.check_circle : Icons.radio_button_unchecked,
                        size: 18, color: c.$1 ? Colors.green : theme.colorScheme.outline),
                    const SizedBox(width: 8),
                    Expanded(child: Text(c.$2, style: theme.textTheme.bodySmall)),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Text('Preview on Google', style: theme.textTheme.labelMedium),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: theme.colorScheme.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$siteHost › blog', style: theme.textTheme.bodySmall),
                  const SizedBox(height: 2),
                  Text(previewTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(color: const Color(0xFF4C7DF0))),
                  const SizedBox(height: 2),
                  Text(previewDesc, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
