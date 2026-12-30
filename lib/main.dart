import 'dart:async';
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/foundation.dart' show kIsWeb, kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:rextra_app/core/theme/app_colors.dart';
import 'package:rextra_app/core/theme/app_typography.dart';

import 'core/brand/brand.dart';
import 'core/router.dart';
import 'features/persona/presentation/persona_missions.dart';
import 'core/storage/secure_storage.dart';
import 'core/network/api_client.dart';
import 'firebase_options.dart';

final authBootstrapProvider = FutureProvider<bool>((ref) async {
  final token = await AppSecureStorage.readToken();
  if (token != null && token.isNotEmpty) {
    ApiClient.attachBearer(token);
    return true;
  }
  return false;
});

void main() {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    // Debug/dev run (flutter run) selalu mulai bersih: sesi login dan cache
    // lokal (mis. persona terakhir) dari run sebelumnya dihapus. Tidak
    // berlaku di build release (production), supaya user tetap login lintas
    // sesi seperti seharusnya.
    if (kDebugMode) {
      try {
        await AppSecureStorage.clearAllLocal();
      } catch (e) {
        // Jangan sampai app gagal tampil karena penyimpanan lokal.
        debugPrint('Gagal menghapus data lokal lama: $e');
      }
    }

    ApiClient.enableDebugSSLBypass();
    if (kIsWeb) setUrlStrategy(PathUrlStrategy());

    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);

    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    runApp(
      const ProviderScope(
        child: RextraApp(),
      ),
    );
  }, (e, st) {
    debugPrint('Uncaught error: $e\n$st');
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
          routerConfig: router,
          // Kenaikan persona diumumkan di halaman mana pun.
          // Ikon jam gelap bila halaman tidak punya kepala biru sendiri.
          builder: (_, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.dark,
            child: PersonaUpgradeListener(
                navigatorKey: rootNavigatorKey, child: child!),
          ),
          scrollBehavior: const _NoGlowScrollBehavior(),
          theme: ThemeData(
            useMaterial3: true,
            fontFamily: 'Poppins',
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF2E6BFF),
              primary: const Color(0xFF2E6BFF),
              secondary: const Color(0xFF102542),
              surface: Colors.white,
            ),
            scaffoldBackgroundColor: Brand.canvas,
            appBarTheme: const AppBarTheme(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.white,
              elevation: 0,
              iconTheme: IconThemeData(color: Color(0xFF102542)),
            ),
            elevatedButtonTheme: ElevatedButtonThemeData(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary600,
                foregroundColor: Colors.white,
                minimumSize: Size(double.infinity, 52.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(Brand.buttonRadius),
                ),
                textStyle: AppTypography.bodyLarge.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            filledButtonTheme: FilledButtonThemeData(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary100,
                foregroundColor: AppColors.primary600,
                minimumSize: Size(double.infinity, 52.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(Brand.buttonRadius),
                ),
                textStyle: AppTypography.bodyLarge.copyWith(
                  color: AppColors.primary600,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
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
