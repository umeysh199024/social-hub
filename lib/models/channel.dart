import 'package:flutter/material.dart';

/// One key/value the backend needs to post to a platform.
class CredentialField {
  const CredentialField(this.key, this.label, {this.secret = true, this.hint});
  final String key;
  final String label;
  final bool secret;
  final String? hint;
}

/// Every place the app can publish to.
/// The `name` of each value (e.g. `facebook`) is what's stored in Firestore
/// and what the backend uses, so don't rename them.
enum Channel {
  website(
    'Website blog',
    Icons.language,
    50000,
    false,
    'Your own site. Each post becomes a search-friendly article page.',
    [],
  ),
  facebook(
    'Facebook',
    Icons.facebook,
    5000,
    false,
    'Posts to your Facebook Page.',
    [
      CredentialField('pageId', 'Page ID', secret: false),
      CredentialField('pageToken', 'Page access token'),
    ],
  ),
  instagram(
    'Instagram',
    Icons.camera_alt_outlined,
    2200,
    true,
    'Business or Creator account linked to your Facebook Page. Needs an image.',
    [
      CredentialField('igUserId', 'Instagram business account ID', secret: false),
      CredentialField('accessToken', 'Page access token', hint: 'Same token as Facebook'),
    ],
  ),
  linkedin(
    'LinkedIn',
    Icons.work_outline,
    3000,
    false,
    'Posts as your company page. The token lasts 60 days.',
    [
      CredentialField('orgId', 'Organization ID', secret: false, hint: 'Numbers only'),
      CredentialField('accessToken', 'Access token'),
    ],
  ),
  threads(
    'Threads',
    Icons.alternate_email,
    500,
    false,
    'The token is refreshed automatically every day.',
    [
      CredentialField('userId', 'Threads user ID', secret: false),
      CredentialField('accessToken', 'Long-lived access token'),
    ],
  ),
  pinterest(
    'Pinterest',
    Icons.push_pin_outlined,
    500,
    true,
    'Creates a Pin on one board. Needs an image.',
    [
      CredentialField('boardId', 'Board ID', secret: false),
      CredentialField('appId', 'App ID', secret: false),
      CredentialField('appSecret', 'App secret'),
      CredentialField('refreshToken', 'Refresh token'),
    ],
  ),
  bluesky(
    'Bluesky',
    Icons.cloud_outlined,
    300,
    false,
    'Use an App Password, not your real password.',
    [
      CredentialField('handle', 'Handle', secret: false, hint: 'yourname.bsky.social'),
      CredentialField('appPassword', 'App password'),
    ],
  ),
  mastodon(
    'Mastodon',
    Icons.forum_outlined,
    500,
    false,
    'Any Mastodon server.',
    [
      CredentialField('instanceUrl', 'Server URL', secret: false, hint: 'https://mastodon.social'),
      CredentialField('accessToken', 'Access token'),
    ],
  ),
  tumblr(
    'Tumblr',
    Icons.article_outlined,
    4000,
    false,
    'Posts to one Tumblr blog.',
    [
      CredentialField('blogName', 'Blog name', secret: false, hint: 'yourblog'),
      CredentialField('clientId', 'OAuth consumer key', secret: false),
      CredentialField('clientSecret', 'OAuth consumer secret'),
      CredentialField('refreshToken', 'Refresh token'),
    ],
  ),
  telegram(
    'Telegram',
    Icons.send_outlined,
    4096,
    false,
    'Posts to your channel through a bot that is an admin there.',
    [
      CredentialField('botToken', 'Bot token'),
      CredentialField('chatId', 'Channel', secret: false, hint: '@yourchannel'),
    ],
  ),
  google(
    'Google Business',
    Icons.storefront_outlined,
    1500,
    false,
    'Posts updates to your Google Business Profile (shows in Google Search & Maps).',
    [
      CredentialField('accountId', 'Account ID', secret: false),
      CredentialField('locationId', 'Location ID', secret: false),
      CredentialField('clientId', 'OAuth client ID', secret: false),
      CredentialField('clientSecret', 'OAuth client secret'),
      CredentialField('refreshToken', 'Refresh token'),
    ],
  );

  const Channel(this.label, this.icon, this.maxLength, this.needsImage, this.hint, this.fields);

  final String label;
  final IconData icon;
  final int maxLength;
  final bool needsImage;
  final String hint;
  final List<CredentialField> fields;

  /// Platforms the app publishes to automatically. Google Business is posted
  /// by hand for now (Google declined API access), via the "Post to Google" button.
  static List<Channel> get auto => values.where((c) => c != Channel.google).toList();

  static Channel? fromName(String name) {
    for (final c in Channel.values) {
      if (c.name == name) return c;
    }
    return null;
  }
}
