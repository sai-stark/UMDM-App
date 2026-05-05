import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'firebase_options.dart';

// Dev-only constant debug token. Register this UUID once in
// Firebase Console → App Check → Manage debug tokens. Do not ship in release.
const _devAppCheckDebugToken = '9824962d-3a59-4b0d-ae3f-fce45ccb8e6f';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await FirebaseAppCheck.instance.activate(
    providerAndroid: kDebugMode
        ? const AndroidDebugProvider(debugToken: _devAppCheckDebugToken)
        : const AndroidPlayIntegrityProvider(),
  );
  runApp(const ProviderScope(child: CdotMdmApp()));
}
