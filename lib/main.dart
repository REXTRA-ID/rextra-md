import 'dart:async';
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:rextra_app/core/theme/app_theme.dart';

import 'core/crash_report.dart';
import 'core/firebase/firebase_setup.dart';
import 'core/phone_back.dart';
import 'core/phone_frame.dart';
import 'core/router.dart';
import 'features/auth/presentation/session_host.dart';
import 'features/notifikasi/push_host.dart';
import 'features/persona/presentation/persona_missions.dart';
import 'core/storage/secure_storage.dart';
import 'core/network/api_client.dart';

final authBootstrapProvider = FutureProvider<bool>((ref) async {
  final token = await AppSecureStorage.readToken();
  if (token != null && token.isNotEmpty) {
    ApiClient.attachBearer(token);
    return true;
  }
  return false;
});

/// Dibuat sekali, supaya tidak berganti setiap kali tampilan dibangun ulang.
final _routerConfig = withPhoneBack(router);

void main() {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    ApiClient.enableDebugSSLBypass();
    if (kIsWeb) setUrlStrategy(PathUrlStrategy());

    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);

    await startFirebase();
    try {
      await startCrashReports();
    } catch (e) {
      debugPrint('Laporan error tidak aktif: $e');
    }
    runApp(
      const ProviderScope(
        child: PhoneFrame(child: RextraApp()),
      ),
    );
  }, (e, st) {
    debugPrint('Uncaught error: $e\n$st');
    reportCrash(e, st);
  });
}

class RextraApp extends ConsumerWidget {
  const RextraApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(authBootstrapProvider);

    return ScreenUtilInit(
      designSize: const Size(393, 852),
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (context, child) {
        return MaterialApp.router(
          debugShowCheckedModeBanner: false,
          title: 'REXTRA',
          routerConfig: _routerConfig,
          // Kenaikan persona diumumkan di halaman mana pun.
          // Ikon jam gelap bila halaman tidak punya kepala biru sendiri.
          builder: (_, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.dark,
            child: PersonaUpgradeListener(
                navigatorKey: rootNavigatorKey,
                child: SessionHost(
                    router: router,
                    child: PushHost(router: router, child: child!))),
          ),
          scrollBehavior: const _NoGlowScrollBehavior(),
          theme: rextraTheme(),
        );
      },
    );
  }
}

class _NoGlowScrollBehavior extends MaterialScrollBehavior {
  const _NoGlowScrollBehavior();
  @override
  Widget buildOverscrollIndicator(
          BuildContext context, Widget child, ScrollableDetails details) =>
      child;

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.stylus,
        PointerDeviceKind.trackpad,
      };
}
