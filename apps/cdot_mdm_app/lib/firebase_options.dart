// Hand-stubbed from android/app/google-services.json.
// Replace with `flutterfire configure` output once iOS/web are added.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError('Web is not configured. Run flutterfire configure.');
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          '${defaultTargetPlatform.name} is not configured. Run flutterfire configure.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBRa0-R39tPQWwi20yCTYchN0lkJRNjeQs',
    appId: '1:1091900502684:android:4294a15cee2c1e4eb03359',
    messagingSenderId: '1091900502684',
    projectId: 'emm-cdot-6a3ee',
    storageBucket: 'emm-cdot-6a3ee.firebasestorage.app',
  );
}
