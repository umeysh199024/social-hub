// Firebase settings for the virtualfilmproduction-8d25c project (Android app).
// Taken from google-services.json. These values identify the project; they are
// not passwords. Access is protected by the login and firestore.rules.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (defaultTargetPlatform == TargetPlatform.android) return android;
    throw UnsupportedError('Social Hub is set up for Android only.');
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCGf_QRGOa4WDr9tO4KIFC6iOcaQ3Z0GUw',
    appId: '1:276856312896:android:33cd5c3afa093ab13f3ba5',
    messagingSenderId: '276856312896',
    projectId: 'virtualfilmproduction-8d25c',
    storageBucket: 'virtualfilmproduction-8d25c.firebasestorage.app',
  );
}
