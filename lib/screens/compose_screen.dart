import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../models/channel.dart';
import '../services/post_service.dart';
import '../theme.dart';
import '../widgets/platform_preview.dart';
import '../widgets/seo_panel.dart';
import '../widgets/ui.dart';

/// Keyword ideas aimed at people in India searching for AI filmmaking.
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

/// Full-screen post creator. Pops with `true` once a post is saved.
class ComposeScreen extends StatefulWidget {
  const ComposeScreen({super.key});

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
  Channel? _previewChannel;
  String _siteHost = 'yourwebsite.com';
  String _siteName = 'Virtual Film Production';

  late final Stream<Set<Channel>> _connected = _svc.watchConnected();

  static DateTime _defaultWhen() {
    final n = DateTime.now().add(const Duration(hours: 1));
    return DateTime(n.year, n.month, n.day, n.hour);
  }

  @override
  void initState() {
    super.initState();
    for (final c in [_title, _text, _link, _seoDescription, ..._custom.values]) {
      c.addListener(_refresh);
    }
    _svc.loadSite().then((site) {
      if (!mounted) return;
      final host = Uri.tryParse((site['baseUrl'] as String?) ?? '')?.host ?? '';
      final name = (site['siteName'] as String?) ?? '';
      setState(() {
        if (host.isNotEmpty) _siteHost = host;
        if (name.isNotEmpty) _siteName = name;
      });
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
    setState(() {
      _when = DateTime(d.year, d.month, d.day, t.hour, t.minute);
      _later = true;
    });
  }

  void _addKeyword([String? value]) {
    final k = (value ?? _keywordInput.text).trim();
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
          : 'Publishing now. Watch it go live in Posts.');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) _snack('Could not save the post: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirmDiscard() async {
    final dirty = _text.text.isNotEmpty || _title.text.isNotEmpty || _image != null;
    if (!dirty) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Discard this post?'),
        content: const Text('Your text and image will be lost.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep editing')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Discard')),
        ],
      ),
    );
    return ok == true;
  }

  // ---------- UI pieces ----------

  Widget _mediaPicker() {
    if (_image == null) {
      return Panel(
        onTap: _pickImage,
        padding: EdgeInsets.zero,
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.violet.withAlpha(40), AppColors.ember.withAlpha(30)],
              ),
            ),
            child: const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_photo_alternate_outlined, size: 40, color: AppColors.text),
                SizedBox(height: 8),
                Text('Add a still or poster', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                SizedBox(height: 2),
                Text('JPG works on every platform', style: TextStyle(color: AppColors.muted, fontSize: 13)),
              ],
            ),
          ),
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        children: [
          AspectRatio(aspectRatio: 16 / 9, child: Image.file(_image!, width: double.infinity, fit: BoxFit.cover)),
          Positioned(
            right: 10,
            top: 10,
            child: Row(
              children: [
                _overlayButton(Icons.swap_horiz, 'Change', _pickImage),
                const SizedBox(width: 8),
                _overlayButton(Icons.close, 'Remove', () => setState(() => _image = null)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _overlayButton(IconData icon, String tooltip, VoidCallback onTap) => Material(
        color: Colors.black.withAlpha(150),
        shape: const CircleBorder(),
        child: IconButton(tooltip: tooltip, icon: Icon(icon, color: Colors.white, size: 20), onPressed: onTap),
      );

  Widget _writingPanel() {
    return Panel(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
      child: Column(
        children: [
          TextField(
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            decoration: const InputDecoration(
              hintText: 'Title',
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
            ),
          ),
          const Divider(height: 1, indent: 12, endIndent: 12),
          TextField(
            controller: _text,
            minLines: 6,
            maxLines: 16,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(fontSize: 16, height: 1.5),
            decoration: const InputDecoration(
              hintText: 'What did you create? Tell the story behind the shot…',
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                const Icon(Icons.auto_awesome, size: 14, color: AppColors.muted),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text('Each platform gets a version that fits it',
                      style: TextStyle(fontSize: 12, color: AppColors.muted)),
                ),
                Text('${_text.text.length}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _keywordsPanel() {
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < _keywords.length; i++)
                InputChip(
                  avatar: i == 0 ? const Icon(Icons.star_rounded, size: 16, color: AppColors.warning) : null,
                  label: Text(hashtagFor(_keywords[i]) ?? _keywords[i]),
                  onDeleted: () => setState(() => _keywords.removeAt(i)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _keywordInput,
            onSubmitted: (_) => _addKeyword(),
            decoration: InputDecoration(
              hintText: 'Add a keyword (first one = main keyword)',
              prefixIcon: const Icon(Icons.tag),
              suffixIcon: IconButton(icon: const Icon(Icons.add_circle, color: AppColors.ember), onPressed: _addKeyword),
            ),
          ),
          const SizedBox(height: 12),
          const Text('Popular in India', style: TextStyle(fontSize: 12, color: AppColors.muted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final k in kSuggestedKeywords)
                  if (!_keywords.contains(k))
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        avatar: const Icon(Icons.add, size: 16),
                        label: Text(k),
                        onPressed: () => _addKeyword(k),
                      ),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _platformPicker(Set<Channel> connected) {
    return Panel(
      child: Column(
        children: [
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 14,
            crossAxisSpacing: 6,
            childAspectRatio: .82,
            children: [
              for (final c in Channel.values)
                _PlatformTile(
                  channel: c,
                  selected: _selected.contains(c),
                  available: connected.contains(c),
                  onTap: () {
                    if (!connected.contains(c)) {
                      _snack('${c.label} isn\'t connected yet. Add it in Settings.');
                      return;
                    }
                    setState(() {
                      if (!_selected.remove(c)) _selected.add(c);
                    });
                  },
                ),
            ],
          ),
          if (connected.length < Channel.values.length) ...[
            const SizedBox(height: 10),
            const Row(
              children: [
                Icon(Icons.lock_outline, size: 14, color: AppColors.muted),
                SizedBox(width: 6),
                Expanded(
                  child: Text('Faded platforms aren\'t connected yet. Connect them in Settings.',
                      style: TextStyle(fontSize: 12, color: AppColors.muted)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _previewSection() {
    final channels = Channel.values.where(_selected.contains).toList();
    if (channels.isEmpty) return const SizedBox.shrink();
    final current = channels.contains(_previewChannel) ? _previewChannel! : channels.first;
    final link = _link.text.trim().isNotEmpty ? _link.text.trim() : 'https://$_siteHost/blog/…';
    final text = current == Channel.website
        ? _websiteBody
        : previewTextFor(
            channel: current,
            text: _text.text,
            keywords: _keywords,
            custom: _custom[current]!.text,
            link: link,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final c in channels)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(c.icon, size: 16, color: c == current ? Colors.white : c.color),
                    label: Text(c.label),
                    selected: c == current,
                    selectedColor: c.color.withAlpha(110),
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _previewChannel = c),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: PlatformPreview(
            key: ValueKey(current),
            channel: current,
            text: text,
            title: _title.text.trim(),
            siteName: _siteName,
            image: _image,
          ),
        ),
        const SizedBox(height: 10),
        Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: Panel(
            padding: EdgeInsets.zero,
            child: ExpansionTile(
              leading: const Icon(Icons.edit_note),
              title: Text('Edit ${current.label} text only', style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text('Optional. Leave empty to use the main text.',
                  style: TextStyle(fontSize: 12, color: AppColors.muted)),
              childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              children: [
                TextField(
                  key: ValueKey('custom-${current.name}'),
                  controller: _custom[current],
                  minLines: current == Channel.website ? 8 : 3,
                  maxLines: current == Channel.website ? 24 : 10,
                  maxLength: current.maxLength,
                  decoration: InputDecoration(
                    hintText: current == Channel.website
                        ? 'Write a longer article for your blog (300+ words is best for Google)'
                        : 'Custom text for ${current.label}',
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _schedulePanel() {
    Widget option(bool later, IconData icon, String title, String subtitle) {
      final selected = _later == later;
      return Expanded(
        child: GestureDetector(
          onTap: () => later ? _pickWhen() : setState(() => _later = false),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: selected ? AppColors.ember.withAlpha(30) : AppColors.surfaceHigh,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: selected ? AppColors.ember : AppColors.line, width: selected ? 1.6 : 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: selected ? AppColors.ember : AppColors.muted),
                const SizedBox(height: 8),
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
              ],
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        option(false, Icons.bolt_rounded, 'Post now', 'Goes out in seconds'),
        const SizedBox(width: 10),
        option(true, Icons.event_rounded, 'Schedule',
            _later ? DateFormat('EEE d MMM, h:mm a').format(_when) : 'Pick a date & time'),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard() && context.mounted) Navigator.of(context).pop(false);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () async {
              if (await _confirmDiscard() && context.mounted) Navigator.of(context).pop(false);
            },
          ),
          title: const Text('New post'),
        ),
        body: StreamBuilder<Set<Channel>>(
          stream: _connected,
          builder: (context, snap) {
            final connected = snap.data ?? {Channel.website};
            if (snap.hasData && !_selectionInitialised) {
              _selected.addAll(connected);
              _selectionInitialised = true;
            }
            _selected.retainWhere(connected.contains);

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                _mediaPicker(),
                const SizedBox(height: 14),
                _writingPanel(),
                const SizedBox(height: 12),
                TextField(
                  controller: _link,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    hintText: 'Link (optional, otherwise we link your new blog article)',
                    prefixIcon: Icon(Icons.link),
                  ),
                ),
                SectionHeader('Keywords & hashtags', trailing: Text('${_keywords.length}', style: const TextStyle(color: AppColors.muted))),
                _keywordsPanel(),
                SectionHeader(
                  'Publish to',
                  trailing: TextButton(
                    onPressed: () => setState(() {
                      if (_selected.length == connected.length) {
                        _selected.clear();
                      } else {
                        _selected.addAll(connected);
                      }
                    }),
                    child: Text(_selected.length == connected.length ? 'Clear' : 'Select all'),
                  ),
                ),
                _platformPicker(connected),
                if (_selected.isNotEmpty) ...[
                  const SectionHeader('Preview'),
                  _previewSection(),
                ],
                if (_selected.contains(Channel.website))
                  SeoPanel(
                    title: _title.text.trim(),
                    body: _websiteBody,
                    keywords: _keywords,
                    hasImage: _image != null,
                    descriptionController: _seoDescription,
                    siteHost: _siteHost,
                  ),
                const SectionHeader('When'),
                _schedulePanel(),
              ],
            );
          },
        ),
        bottomNavigationBar: SafeArea(
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            decoration: const BoxDecoration(
              color: AppColors.bg,
              border: Border(top: BorderSide(color: AppColors.line)),
            ),
            child: GradientButton(
              busy: _busy,
              icon: _later ? Icons.schedule_send_rounded : Icons.send_rounded,
              label: _selected.isEmpty
                  ? 'Choose where to post'
                  : _later
                      ? 'Schedule to ${_selected.length} ${_selected.length == 1 ? 'platform' : 'platforms'}'
                      : 'Publish to ${_selected.length} ${_selected.length == 1 ? 'platform' : 'platforms'}',
              onPressed: _submit,
            ),
          ),
        ),
      ),
    );
  }
}

class _PlatformTile extends StatelessWidget {
  const _PlatformTile({required this.channel, required this.selected, required this.available, required this.onTap});

  final Channel channel;
  final bool selected;
  final bool available;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Opacity(
        opacity: available ? 1 : .35,
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                ChannelAvatar(
                  channel: channel,
                  size: 54,
                  active: selected,
                  ring: selected ? channel.color : null,
                ),
                if (selected)
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Container(
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.ember),
                      padding: const EdgeInsets.all(2),
                      child: const Icon(Icons.check, size: 14, color: Colors.white),
                    ),
                  ),
                if (!available)
                  const Positioned(
                    right: -2,
                    bottom: -2,
                    child: Icon(Icons.lock, size: 16, color: AppColors.muted),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              channel == Channel.google
                  ? 'Google'
                  : channel == Channel.website
                      ? 'Blog'
                      : channel.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? AppColors.text : AppColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
