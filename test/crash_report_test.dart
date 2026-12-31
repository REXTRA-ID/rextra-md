import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/core/crash_report.dart';

void main() {
  test('data pribadi tidak ikut terkirim', () {
    final text = crashText(
        StateError('gagal untuk budi.s+1@kampus.ac.id nomor 081338874580 '
            'token eyJhbGciOi.eyJ1c2VyIjoi.c2lnbmF0dXJl '
            'di https://api.rextra.id/portofolio/budi?email=budi'));
    expect(text, startsWith('StateError: '));
    for (final secret in ['budi', '0813388', 'eyJ']) {
      expect(text, isNot(contains(secret)));
    }
  });

  test('isi yang gagal dibaca tidak ikut terkirim', () {
    final text = crashText(
        const FormatException('Unexpected character', 'CV milik Budi', 3));
    expect(text, contains('Unexpected character'));
    expect(text, isNot(contains('Budi')));
  });

  test('gangguan jaringan dan jawaban server bukan kerusakan aplikasi', () {
    final request = RequestOptions(path: '/x');
    expect(
        worthReporting(DioException.connectionError(
            requestOptions: request, reason: 'mati')),
        isFalse);
    expect(worthReporting(StateError('x')), isTrue);
  });

  test('error tampilan dan error lepas sama-sama dilaporkan', () async {
    final oldFlutter = FlutterError.onError;
    final oldPlatform = PlatformDispatcher.instance.onError;
    final sent = <(String, bool)>[];
    try {
      FlutterError.onError = (_) {};
      watchCrashes((text, stack, {required fatal}) async {
        sent.add((text, fatal));
      });
      FlutterError.onError!(
          FlutterErrorDetails(exception: StateError('layar'), silent: false));
      FlutterError.onError!(
          FlutterErrorDetails(exception: StateError('sepele'), silent: true));
      expect(
          PlatformDispatcher.instance.onError!(
              StateError('lepas'), StackTrace.current),
          isTrue);
    } finally {
      FlutterError.onError = oldFlutter;
      PlatformDispatcher.instance.onError = oldPlatform;
    }
    expect(sent, [
      ('StateError: Bad state: layar', true),
      ('StateError: Bad state: lepas', false),
    ]);
  });

  test('pengirim yang rusak tidak menimbulkan error baru', () async {
    final oldPlatform = PlatformDispatcher.instance.onError;
    final oldFlutter = FlutterError.onError;
    try {
      watchCrashes((text, stack, {required fatal}) async => throw 'rusak');
      PlatformDispatcher.instance.onError!(StateError('x'), StackTrace.empty);
      await Future<void>.delayed(Duration.zero);
    } finally {
      PlatformDispatcher.instance.onError = oldPlatform;
      FlutterError.onError = oldFlutter;
    }
  });
}
