import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';

/// Project utama aplikasi, dipakai login Google dan notifikasi HP.
Future<void> startFirebase() async {
  try {
    await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform);
  } on FirebaseException catch (e) {
    // google-services.json masih dari project lain. Aplikasi tetap jalan
    // dengan project itu, tanpa notifikasi, pembaruan langsung, dan login Google.
    if (e.code != 'duplicate-app') rethrow;
    debugPrint(
        'google-services.json tidak cocok dengan firebase_options.dart.');
  }
}
