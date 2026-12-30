import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/brand/brand.dart';
import '../../core/brand/brand_widgets.dart';
import 'push.dart';

void _say(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

/// Sakelar notifikasi di Profil. Tidak tampil kalau HP atau server belum
/// mendukung.
class PushSwitchCard extends ConsumerStatefulWidget {
  const PushSwitchCard({super.key});

  @override
  ConsumerState<PushSwitchCard> createState() => _PushSwitchCardState();
}

class _PushSwitchCardState extends ConsumerState<PushSwitchCard> {
  bool _busy = false;

  Future<void> _set(bool on) async {
    setState(() => _busy = true);
    final n = ref.read(pushProvider.notifier);
    final error = on ? await n.turnOn() : await n.turnOff();
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) _say(context, error);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(pushProvider);
    if (state == PushState.unavailable) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: BrandCard(
        padding: EdgeInsets.zero,
        child: Material(
          type: MaterialType.transparency,
          child: SwitchListTile(
            contentPadding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
            secondary: const BrandIconTile(
                icon: Icons.notifications_rounded, size: 42),
            title: Text('Notifikasi',
                style:
                    Brand.text(15, color: Brand.ink, weight: FontWeight.w600)),
            subtitle: Text('Pembayaran, masa paket, dan tenggat kegiatan',
                style: Brand.text(12.5)),
            value: state == PushState.on,
            onChanged: _busy ? null : _set,
          ),
        ),
      ),
    );
  }
}

/// Ajakan menyalakan notifikasi di tempat yang membutuhkannya. Hilang setelah
/// dinyalakan atau ditunda; sakelarnya tetap ada di Profil.
class PushPrompt extends ConsumerStatefulWidget {
  const PushPrompt({super.key, required this.message});
  final String message;

  @override
  ConsumerState<PushPrompt> createState() => _PushPromptState();
}

class _PushPromptState extends ConsumerState<PushPrompt> {
  static const _laterKey = 'push_prompt_later';
  bool _hidden = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((sp) {
      if (mounted) setState(() => _hidden = sp.getBool(_laterKey) == true);
    });
  }

  Future<void> _later() async {
    setState(() => _hidden = true);
    await (await SharedPreferences.getInstance()).setBool(_laterKey, true);
  }

  Future<void> _turnOn() async {
    setState(() => _busy = true);
    final error = await ref.read(pushProvider.notifier).turnOn();
    if (!mounted) return;
    setState(() => _busy = false);
    _say(context, error ?? 'Notifikasi menyala.');
  }

  @override
  Widget build(BuildContext context) {
    if (_hidden || ref.watch(pushProvider) != PushState.off) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: BrandCard(
        flat: true,
        color: Brand.ice,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.message,
                style:
                    Brand.text(14, color: Brand.ink, weight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(
                'Isinya hanya pembayaran, masa paket, dan tenggat kegiatan. '
                'Bisa dimatikan di Profil.',
                style: Brand.text(13)),
            const SizedBox(height: 4),
            Wrap(spacing: 8, children: [
              TextButton(
                  onPressed: _busy ? null : _turnOn,
                  child: const Text('Nyalakan')),
              TextButton(
                  onPressed: _busy ? null : _later,
                  child: const Text('Nanti saja')),
            ]),
          ],
        ),
      ),
    );
  }
}
