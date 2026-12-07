import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../models/channel.dart';
import '../models/post.dart';

/// Everything the app reads from or writes to Firebase.
/// The app never talks to Facebook, LinkedIn etc. directly: it saves a post
/// in Firestore and the backend (functions/) does the publishing.
class PostService {
  PostService._();
  static final instance = PostService._();

  final _db = FirebaseFirestore.instance;
  final _storage = FirebaseStorage.instance;

  CollectionReference<Map<String, dynamic>> get _posts => _db.collection('posts');

  // ---------- Posts ----------

  Future<String> uploadImage(File file) async {
    final ext = file.path.split('.').last.toLowerCase();
    final type = ext == 'png' ? 'image/png' : (ext == 'webp' ? 'image/webp' : 'image/jpeg');
    final ref = _storage.ref('post_images/${DateTime.now().millisecondsSinceEpoch}.$ext');
    await ref.putFile(file, SettableMetadata(contentType: type));
    return ref.getDownloadURL();
  }

  Future<void> createPost({
    required String title,
    required String text,
    required String seoDescription,
    required List<Channel> channels,
    required Map<Channel, String> customTexts,
    required List<String> keywords,
    required DateTime scheduledAt,
    String? imageUrl,
    String? link,
  }) {
    return _posts.add({
      'title': title,
      'text': text,
      'seoDescription': seoDescription,
      'channels': channels.map((c) => c.name).toList(),
      'customTexts': {for (final e in customTexts.entries) e.key.name: e.value},
      'keywords': keywords,
      'imageUrl': imageUrl,
      'link': link,
      'status': 'scheduled',
      'scheduledAt': Timestamp.fromDate(scheduledAt),
      'results': <String, dynamic>{},
      'createdBy': FirebaseAuth.instance.currentUser?.email,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<List<Post>> watchPosts() => _posts
      .orderBy('scheduledAt', descending: true)
      .limit(100)
      .snapshots()
      .map((s) => s.docs.map(Post.fromDoc).toList());

  /// Re-sends to the platforms that failed (ones that worked are skipped).
  Future<void> retry(Post p) =>
      _posts.doc(p.id).update({'status': 'scheduled', 'scheduledAt': Timestamp.now()});

  Future<void> delete(Post p) => _posts.doc(p.id).delete();

  // ---------- Platform connections ----------

  Stream<Set<Channel>> watchConnected() =>
      _db.collection('connections').snapshots().map((s) {
        final set = <Channel>{Channel.website};
        for (final d in s.docs) {
          final c = Channel.fromName(d.id);
          if (c != null && d.data()['connected'] == true) set.add(c);
        }
        return set;
      });

  /// Keys are write-only from the app: the security rules stop anyone reading
  /// them back, only the backend can. Empty fields keep the saved value.
  Future<void> saveCredentials(Channel c, Map<String, String> values) async {
    final clean = <String, String>{
      for (final e in values.entries)
        if (e.value.trim().isNotEmpty) e.key: e.value.trim(),
    };
    if (clean.isEmpty) return;
    await _db.doc('credentials/${c.name}').set(clean, SetOptions(merge: true));
    await _db.doc('connections/${c.name}').set(
      {'connected': true, 'updatedAt': FieldValue.serverTimestamp()},
      SetOptions(merge: true),
    );
  }

  Future<void> disconnect(Channel c) async {
    await _db.doc('credentials/${c.name}').delete();
    await _db.doc('connections/${c.name}').delete();
  }

  // ---------- Website / SEO settings ----------

  Future<Map<String, dynamic>> loadSite() async =>
      (await _db.doc('hub/site_settings').get()).data() ?? <String, dynamic>{};

  Future<void> saveSite(Map<String, String> values) =>
      _db.doc('hub/site_settings').set(values, SetOptions(merge: true));
}
