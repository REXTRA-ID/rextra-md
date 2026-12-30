import 'dart:async';

import 'package:rextra_app/features/notifikasi/push.dart';

class FakePush implements PushMessaging {
  FakePush({this.permission = true, this.project = 'rextra-environment'});

  bool permission;
  bool asked = false;
  bool forgotten = false;
  String? project;
  String? launch;
  final changes = StreamController<String>.broadcast();
  final taps = StreamController<String?>.broadcast();
  final notices = StreamController<PushNotice>.broadcast();

  @override
  String? get projectId => project;
  @override
  Future<bool> allowed() async => permission;
  @override
  Future<bool> ask() async {
    asked = true;
    return permission;
  }

  @override
  Future<String?> token() async => 'token-hp';
  @override
  Future<void> forget() async => forgotten = true;
  @override
  Stream<String> get tokenChanges => changes.stream;
  @override
  Future<String?> launchRoute() async => launch;
  @override
  Stream<String?> get opened => taps.stream;
  @override
  Stream<PushNotice> get foreground => notices.stream;
}
