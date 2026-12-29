import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// A canned HTTP response.
class FakeReply {
  final int status;
  final Object? body;
  const FakeReply(this.status, this.body);

  /// Koneksi putus sebelum ada jawaban.
  const FakeReply.offline() : this(0, null);
}

/// Answers Dio requests from a table keyed by `METHOD /path` (no query) and
/// records every request, so tests can check what the app sent.
class FakeAdapter implements HttpClientAdapter {
  final Map<String, FakeReply> replies;
  final List<RequestOptions> requests = [];
  final List<Object?> bodies = [];

  /// Optional delay before every answer, to test what the user sees meanwhile.
  Duration delay = Duration.zero;

  FakeAdapter(this.replies);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    bodies.add(options.data);
    final key = '${options.method} ${options.path}';
    final reply = replies[key];
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (reply?.status == 0) throw const SocketException('offline');
    if (reply == null) {
      return ResponseBody.fromString(
        jsonEncode({'message': 'no fake reply for $key'}),
        404,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    if (reply.body is Uint8List) {
      return ResponseBody.fromBytes(reply.body as Uint8List, reply.status,
          headers: {
            Headers.contentTypeHeader: ['image/jpeg'],
          });
    }
    final text =
        reply.body is String ? reply.body as String : jsonEncode(reply.body);
    return ResponseBody.fromString(
      text,
      reply.status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Reads test/fixtures/<name> (real responses captured from the backend).
Object? fixture(String name) =>
    jsonDecode(File('test/fixtures/$name').readAsStringSync());

/// Reads binary test/fixtures/<name>, e.g. a photo.
Uint8List fixtureBytes(String name) =>
    File('test/fixtures/$name').readAsBytesSync();

Dio fakeDio(FakeAdapter adapter) => Dio(
      BaseOptions(baseUrl: 'http://test/api/v1', validateStatus: (_) => true),
    )..httpClientAdapter = adapter;
