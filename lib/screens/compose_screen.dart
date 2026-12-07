import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../models/channel.dart';
import '../services/post_service.dart';
import '../widgets/seo_panel.dart';

/// Keyword ideas aimed at people in India searching for AI filmmaking.
/// Edit this list any time.
const kSuggestedKeywords = [
  'AI filmmaking',
  'AI filmmaking India',
  'virtual film production',
  'virtual production studio India',
  'AI film studio India',
  'AI video production',
  'AI ad films',
  'generative AI film',
  'AI music video',
  'AI short film',
];

class ComposeScreen extends StatefulWidget {
  const ComposeScreen({super.key, this.onPosted});

  final VoidCallback? onPosted;

  @override
  State<ComposeScreen> createState() => _ComposeScreenState();
}

class _ComposeScreenState extends State<ComposeScreen> {
  final _svc = PostService.instance;

  final _title = TextEditingController();
  final _text = TextEditingController();
  final _link = TextEditingController();
  final _seoDescription = TextEditingController();
  final _keywordInput = TextEditingController();
  final Map<Channel, TextEditingController> _custom = {
    for (final c in Channel.values) c: TextEditingController(),
  };

  final Set<Channel> _selected = {};
  final List<String> _keywords = ['AI filmmaking', 'virtual film production'];
  File? _image;
  bool _later = false;
  DateTime _when = _defaultWhen();
  bool _busy = false;
  bool _selectionInitialised = false;
  String _siteHost = 'yourwebsite.com';

  late final Stream<Set<Channel>> _connected = _svc.watchConnected();

  static DateTime _defaultWhen() {
    final n = DateTime.now().add(const Duration(hours: 1));
    return DateTime(n.year, n.month, n.day, n.hour);
  }

  @override
  void initState() {
    super.initState();
    for (final c in [_title, _text, _seoDescription, _custom[Channel.website]!]) {
      c.addListener(_refresh);
    }
    _svc.loadSite().then((site) {
      final url = (site['baseUrl'] as String?) ?? '';
      final host = Uri.tryParse(url)?.host ?? '';
      if (host.isNotEmpty && mounted) setState(() => _siteHost = host);
    }).catchError((_) {});
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    for (final c in [_title, _text, _link, _seoDescription, _keywordInput, ..._custom.values]) {
      c.dispose();
    }
    super.dispose();
  }

  // ---------- actions ----------

  Future<void> _pickImage() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2048, imageQuality: 88);
    if (x != null) setState(() => _image = File(x.path));
  }

  Future<void> _pickWhen() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _when.isBefore(now) ? now : _when,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_when));
    if (t == null) return;
    setState(() => _when = DateTime(d.year, d.month, d.day, t.hour, t.minute));
  }

  void _addKeyword() {
    final k = _keywordInput.text.trim();
    if (k.isEmpty || _keywords.contains(k)) return;
    setState(() {
      _keywords.add(k);
      _keywordInput.clear();
    });
  }

  String get _websiteBody {
    final custom = _custom[Channel.website]!.text.trim();
    return custom.isNotEmpty ? custom : _text.text.trim();
  }

  String? _validate() {
    if (_selected.isEmpty) return 'Pick at least one place to post.';
    if (_text.text.trim().isEmpty && _image == null) return 'Write something or add an image.';
    final needImage = _selected.where((c) => c.needsImage).toList();
    if (needImage.isNotEmpty && _image == null) {
      return '${needImage.map((c) => c.label).join(' and ')} need an image.';
    }
    if (_selected.contains(Channel.website) && _title.text.trim().isEmpty) {
      return 'Add a title for the blog article.';
    }
    if (_later && _when.isBefore(DateTime.now())) return 'The scheduled time is in the past.';
    return null;
  }

  void _snack(String msg) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _submit() async {
    final error = _validate();
    if (error != null) {
      _snack(error);
      return;
    }
    setState(() => _busy = true);
    try {
      String? imageUrl;
      if (_image != null) imageUrl = await _svc.uploadImage(_image!);
      final link = _link.text.trim();
      await _svc.createPost(
        title: _title.text.trim(),
        text: _text.text.trim(),
        seoDescription: _seoDescription.text.trim(),
        channels: Channel.values.where(_selected.contains).toList(),
        customTexts: {
          for (final c in _selected)
            if (_custom[c]!.text.trim().isNotEmpty) c: _custom[c]!.text.trim(),
        },
        keywords: List.of(_keywords),
        imageUrl: imageUrl,
        link: link.isEmpty ? null : link,
        scheduledAt: _later ? _when : DateTime.now(),
      );
      if (!mounted) return;
      _snack(_later
          ? 'Scheduled for ${DateFormat('EEE d MMM, h:mm a').format(_when)}'
          : 'Publishing now. Results appear in the Posts tab.');
      _clear();
      widget.onPosted?.call();
    } catch (e) {
      if (mounted) _snack('Could not save the post: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _clear() {
    for (final c in [_title, _text, _link, _seoDescription, ..._custom.values]) {
      c.clear();
    }
    setState(() {
      _image = null;
      _later = false;
      _when = _defaultWhen();
    });
  }

  // ---------- UI ----------

  Widget _section(String text) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 8),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      );

  Widget _imagePicker() {
    if (_image == null) {
      return OutlinedButton.icon(
        onPressed: _pickImage,
        icon: const Icon(Icons.add_photo_alternate_outlined),
        label: const Text('Add image (JPG works everywhere)'),
      );
    }
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.file(_image!, height: 200, width: double.infinity, fit: BoxFit.cover),
        ),
        Positioned(
          top: 8,
          right: 8,
          child: IconButton.filledTonal(
            tooltip: 'Remove image',
            icon: const Icon(Icons.close),
            onPressed: () => setState(() => _image = null),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    const border = OutlineInputBorder();
    return StreamBuilder<Set<Channel>>(
      stream: _connected,
      builder: (context, snap) {
        final connected = snap.data ?? {Channel.website};
        if (snap.hasData && !_selectionInitialised) {
          _selected.addAll(connected);
          _selectionInitialised = true;
        }
        _selected.retainWhere(connected.contains);

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            _section('Your post'),
            TextField(
              controller: _title,
              decoration: const InputDecoration(
                labelText: 'Title',
                helperText: 'Used for the blog article, Pinterest and Tumblr',
                border: border,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _text,
              minLines: 5,
              maxLines: 14,
              decoration: InputDecoration(
                labelText: 'What do you want to say?',
                alignLabelWithHint: true,
                helperText: '${_text.text.length} characters · each platform gets a version that fits it',
                border: border,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _link,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Link (optional)',
                helperText: 'Leave empty to link to the new blog article',
                border: border,
              ),
            ),
            const SizedBox(height: 12),
            _imagePicker(),

            _section('Keywords & hashtags'),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final k in _keywords)
                  InputChip(label: Text(k), onDeleted: () => setState(() => _keywords.remove(k))),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _keywordInput,
              onSubmitted: (_) => _addKeyword(),
              decoration: InputDecoration(
                labelText: 'Add a keyword',
                helperText: 'The first one is your main keyword. They also become hashtags.',
                border: border,
                suffixIcon: IconButton(icon: const Icon(Icons.add), onPressed: _addKeyword),
              ),
            ),
            const SizedBox(height: 8),
            Text('Ideas for India', style: Theme.of(context).textTheme.labelMedium),
            Wrap(
              spacing: 8,
              children: [
                for (final k in kSuggestedKeywords)
                  if (!_keywords.contains(k))
                    ActionChip(
                      avatar: const Icon(Icons.add, size: 16),
                      label: Text(k),
                      onPressed: () => setState(() => _keywords.add(k)),
                    ),
              ],
            ),

            _section('Where to post'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in Channel.values)
                  FilterChip(
                    avatar: Icon(c.icon, size: 18),
                    label: Text(c.label),
                    selected: _selected.contains(c),
                    onSelected: connected.contains(c)
                        ? (v) => setState(() {
                              if (v) {
                                _selected.add(c);
                              } else {
                                _selected.remove(c);
                              }
                            })
                        : null,
                  ),
              ],
            ),
            if (connected.length < Channel.values.length)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Greyed-out platforms aren\'t connected yet. Add them in Settings.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),

            if (_selected.contains(Channel.website))
              SeoPanel(
                title: _title.text.trim(),
                body: _websiteBody,
                keywords: _keywords,
                hasImage: _image != null,
                descriptionController: _seoDescription,
                siteHost: _siteHost,
              ),

            if (_selected.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: ExpansionTile(
                    title: const Text('Customise text per platform'),
                    subtitle: const Text('Optional. Empty means the main text, trimmed and tagged to fit.'),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    children: [
                      for (final c in Channel.values.where(_selected.contains))
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: TextField(
                            controller: _custom[c],
                            minLines: c == Channel.website ? 6 : 2,
                            maxLines: c == Channel.website ? 20 : 8,
                            maxLength: c.maxLength,
                            decoration: InputDecoration(
                              labelText: c == Channel.website ? 'Website article (longer is better for Google)' : c.label,
                              prefixIcon: Icon(c.icon),
                              border: border,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

            _section('When'),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Post now'), icon: Icon(Icons.bolt)),
                ButtonSegment(value: true, label: Text('Schedule'), icon: Icon(Icons.schedule)),
              ],
              selected: {_later},
              onSelectionChanged: (s) => setState(() => _later = s.first),
            ),
            if (_later)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event),
                title: Text(DateFormat('EEE d MMM yyyy, h:mm a').format(_when)),
                trailing: TextButton(onPressed: _pickWhen, child: const Text('Change')),
              ),
            const SizedBox(height: 24),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              onPressed: _busy ? null : _submit,
              icon: _busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(_later ? Icons.schedule_send : Icons.send),
              label: Text(_later ? 'Schedule post' : 'Publish everywhere'),
            ),
          ],
        );
      },
    );
  }
}
