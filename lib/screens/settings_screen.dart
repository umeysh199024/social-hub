import 'package:flutter/material.dart';

import '../models/channel.dart';
import '../services/post_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final Stream<Set<Channel>> _connected = PostService.instance.watchConnected();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return StreamBuilder<Set<Channel>>(
      stream: _connected,
      builder: (context, snap) {
        final connected = snap.data ?? {Channel.website};
        return ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            ListTile(
              leading: const Icon(Icons.language),
              title: const Text('Website & SEO details'),
              subtitle: const Text('Company name, web address, city: used on blog pages and for Google'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SiteSettingsPage())),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text('Platforms (${connected.length - 1} of ${Channel.values.length - 1} connected)',
                  style: theme.textTheme.titleSmall),
            ),
            for (final c in Channel.values.where((c) => c != Channel.website))
              ListTile(
                leading: Icon(c.icon),
                title: Text(c.label),
                subtitle: Text(connected.contains(c) ? 'Connected' : 'Not connected'),
                trailing: Icon(
                  connected.contains(c) ? Icons.check_circle : Icons.add_circle_outline,
                  color: connected.contains(c) ? Colors.green : theme.colorScheme.outline,
                ),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ConnectChannelPage(channel: c, connected: connected.contains(c)),
                )),
              ),
          ],
        );
      },
    );
  }
}

class ConnectChannelPage extends StatefulWidget {
  const ConnectChannelPage({super.key, required this.channel, required this.connected});
  final Channel channel;
  final bool connected;

  @override
  State<ConnectChannelPage> createState() => _ConnectChannelPageState();
}

class _ConnectChannelPageState extends State<ConnectChannelPage> {
  late final Map<String, TextEditingController> _fields = {
    for (final f in widget.channel.fields) f.key: TextEditingController(),
  };
  bool _busy = false;

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final values = {for (final e in _fields.entries) e.key: e.value.text};
    if (!widget.connected && values.values.any((v) => v.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fill in every field.')));
      return;
    }
    setState(() => _busy = true);
    try {
      await PostService.instance.saveCredentials(widget.channel, values);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disconnect() async {
    await PostService.instance.disconnect(widget.channel);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.channel;
    return Scaffold(
      appBar: AppBar(title: Text('Connect ${c.label}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(c.hint),
          const SizedBox(height: 4),
          Text(
            widget.connected
                ? 'Connected. Saved keys are hidden; leave a field empty to keep it.'
                : 'See the setup guide (README) for where to find each key.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          for (final f in c.fields)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextField(
                controller: _fields[f.key],
                obscureText: f.secret,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: f.label,
                  hintText: f.hint,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(widget.connected ? 'Update keys' : 'Connect'),
          ),
          if (widget.connected) ...[
            const SizedBox(height: 8),
            OutlinedButton(onPressed: _busy ? null : _disconnect, child: const Text('Disconnect')),
          ],
        ],
      ),
    );
  }
}

class SiteSettingsPage extends StatefulWidget {
  const SiteSettingsPage({super.key});

  @override
  State<SiteSettingsPage> createState() => _SiteSettingsPageState();
}

class _SiteSettingsPageState extends State<SiteSettingsPage> {
  static const _spec = <(String, String, String?)>[
    ('siteName', 'Company name', 'Virtual Film Production'),
    ('baseUrl', 'Website address', 'https://yourdomain.com'),
    ('tagline', 'One-line description', 'AI filmmaking studio in India'),
    ('logoUrl', 'Logo image URL (optional)', 'https://yourdomain.com/logo.png'),
    ('city', 'City', null),
    ('region', 'State', null),
    ('phone', 'Phone (optional)', '+91 …'),
    ('email', 'Contact email (optional)', null),
  ];

  final Map<String, TextEditingController> _c = {for (final s in _spec) s.$1: TextEditingController()};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    PostService.instance.loadSite().then((data) {
      for (final s in _spec) {
        _c[s.$1]!.text = (data[s.$1] as String?) ?? '';
      }
      if (mounted) setState(() => _loading = false);
    }).catchError((_) {
      if (mounted) setState(() => _loading = false);
    });
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    await PostService.instance.saveSite({for (final e in _c.entries) e.key: e.value.text.trim()});
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Website & SEO details')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final s in _spec)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextField(
                      controller: _c[s.$1],
                      decoration: InputDecoration(
                        labelText: s.$2,
                        hintText: s.$3,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                FilledButton(onPressed: _save, child: const Text('Save')),
              ],
            ),
    );
  }
}
