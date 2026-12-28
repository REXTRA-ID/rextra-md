import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Membuka tautan di luar aplikasi (browser, WhatsApp); true bila terbuka.
typedef OpenExternal = Future<bool> Function(Uri uri);

final openExternalProvider = Provider<OpenExternal>(
    (_) => (uri) => launchUrl(uri, mode: LaunchMode.externalApplication));
