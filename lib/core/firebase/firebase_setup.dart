import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';

/// Project utama aplikasi. Notifikasi HP hanya bisa memakai project ini.
Future<void> startFirebase() async {
  try {
    await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform);
  } on FirebaseException catch (e) {
    // google-services.json masih dari project lain. Aplikasi tetap jalan
    // dengan project itu; notifikasi dan pembaruan langsung yang menyesuaikan.
    if (e.code != 'duplicate-app') rethrow;
    debugPrint(
        'google-services.json tidak cocok dengan firebase_options.dart.');
  }
}

bool get _separateGoogleLogin =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// Client web milik project login Google di Android. Tanpa ini nilainya
/// diambil dari google-services.json, yang bisa milik project lain.
String? get googleServerClientId => _separateGoogleLogin
    ? '176034778877-1gm9603heu4d2b671bn6j52j0e1sc5h9.apps.googleusercontent.com'
    : null;

/// Firebase Auth untuk masuk dengan Google.
Future<FirebaseAuth> googleLoginAuth() async {
  if (!_separateGoogleLogin) return FirebaseAuth.instance;
  final app = await Firebase.initializeApp(
      name: 'login-google', options: DefaultFirebaseOptions.androidGoogleLogin);
  return FirebaseAuth.instanceFor(app: app);
}
