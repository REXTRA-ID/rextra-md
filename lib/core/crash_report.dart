import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Laporan error dari HP pengguna, dibaca di Firebase Crashlytics. Hanya aktif
/// di versi rilis untuk Android dan iOS, dan tidak pernah memuat nama, email,
/// atau isi yang ditulis pengguna.
typedef CrashSender = Future<void> Function(String text, StackTrace? stack,
    {required bool fatal});

CrashSender? _sender;

Future<void> startCrashReports() async {
  if (kIsWeb ||
      (defaultTargetPlatform != TargetPlatform.android &&
          defaultTargetPlatform != TargetPlatform.iOS)) {
    return;
  }
  final crashlytics = FirebaseCrashlytics.instance;
  await crashlytics.setCrashlyticsCollectionEnabled(kReleaseMode);
  if (!kReleaseMode) return;
  watchCrashes((text, stack, {required fatal}) =>
      crashlytics.recordError(text, stack, fatal: fatal, printDetails: false));
}

/// Menangkap error tampilan dan error yang tidak ditangani siapa pun.
@visibleForTesting
void watchCrashes(CrashSender sender) {
  _sender = sender;
  final show = FlutterError.onError;
  FlutterError.onError = (details) {
    show?.call(details);
    // Error tampilan membuat sebagian layar kosong bagi pengguna.
    if (!details.silent) {
      reportCrash(details.exception, details.stack, fatal: true);
    }
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('Uncaught error: $error\n$stack');
    reportCrash(error, stack);
    return true;
  };
}

/// Aman dipanggil kapan saja; tidak melakukan apa-apa bila laporan mati.
void reportCrash(Object error, StackTrace? stack, {bool fatal = false}) {
  final sender = _sender;
  if (sender == null || !worthReporting(error)) return;
  unawaited(sender(crashText(error), stack, fatal: fatal).catchError(
      (Object e) => debugPrint('Laporan error tidak terkirim: $e')));
}

/// Sinyal putus dan jawaban gagal dari server sudah tercatat di server.
@visibleForTesting
bool worthReporting(Object error) => error is! DioException;

@visibleForTesting
String crashText(Object error) {
  // FormatException ikut memuat teks yang gagal dibaca, misalnya isi CV.
  final message = error is FormatException ? error.message : '$error';
  final clean = message
      .replaceAll(RegExp(r'https?://\S+'), '[alamat]')
      .replaceAll(RegExp(r'\S+@\S+'), '[email]')
      .replaceAll(RegExp(r'eyJ[\w-]+(\.[\w-]+)*'), '[token]')
      .replaceAll(RegExp(r'\+?\d[\d -]{6,}\d'), '[nomor]');
  return '${error.runtimeType}: '
      '${clean.length > 500 ? clean.substring(0, 500) : clean}';
}
