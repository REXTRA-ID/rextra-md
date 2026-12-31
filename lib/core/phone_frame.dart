import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'brand/brand.dart';

/// Di browser laptop, aplikasi tampil seukuran HP di tengah layar: halamannya
/// memang dirancang untuk HP. Harus di luar ScreenUtilInit, karena ukuran di
/// dalamnya dihitung dari lebar layar.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child, this.enabled = kIsWeb});

  final Widget child;
  final bool enabled;

  static const _phone = Size(430, 932);

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    if (!enabled || media.size.width < 600) return child;
    final size = Size(_phone.width, math.min(media.size.height, _phone.height));
    return ColoredBox(
      color: Brand.tint,
      child: Center(
        child: SizedBox.fromSize(
          size: size,
          child: MediaQuery(
              data: media.copyWith(size: size), child: ClipRect(child: child)),
        ),
      ),
    );
  }
}
