import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/brand/brand.dart';
import '../../core/brand/brand_widgets.dart';
import '../../core/utils/indo_date.dart';
import '../../core/utils/nav_utils.dart';
import '../auth/data/auth_service.dart';
import '../auth/presentation/widgets/auth_kit.dart';
import '../club/data/club_repository.dart';
import '../kenalidiri/kenalidiri_controller.dart';

const _word = 'HAPUS';

/// Menghapus akun secara permanen. Mengetik HAPUS mencegah salah tekan.
class DeleteAccountPage extends ConsumerStatefulWidget {
  const DeleteAccountPage({super.key, this.auth});

  /// Untuk tes; tanpa ini memakai layanan biasa.
  final AuthService? auth;

  @override
  ConsumerState<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends ConsumerState<DeleteAccountPage> {
  late final AuthService _auth = widget.auth ?? AuthService();
  final _confirm = TextEditingController();
  bool _deleting = false;
  String? _fieldError;
  DeleteAccountFailure? _failure;

  @override
  void dispose() {
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_confirm.text.trim().toUpperCase() != _word) {
      setState(() => _fieldError = 'Ketik $_word untuk melanjutkan.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _deleting = true;
      _fieldError = null;
      _failure = null;
    });
    var result = 'Akunmu sudah dihapus.';
    try {
      await _auth.deleteAccount();
    } on DeleteAccountFailure catch (e) {
      if (!mounted) return;
      if (!e.sessionEnded) {
        // Pembayaran yang baru masuk mengubah paket yang disebut di atas.
        if (e.unpaidBill) ref.invalidate(membershipStatusProvider);
        setState(() {
          _deleting = false;
          _failure = e;
        });
        return;
      }
      // Bisa jadi percobaan sebelumnya berhasil tapi jawabannya tidak sampai.
      result = e.message;
    }
    if (!mounted) return;
    forgetAccount(ref);
    final messenger = ScaffoldMessenger.of(context);
    context.go('/login');
    messenger.showSnackBar(SnackBar(content: Text(result)));
  }

  @override
  Widget build(BuildContext context) {
    final plan = ref.watch(membershipStatusProvider).valueOrNull;
    final until = plan?.expiredAt;
    final running = until != null && until.isAfter(DateTime.now());
    return PopScope(
      // Hasilnya harus terlihat: jangan ditinggal di tengah proses.
      canPop: !_deleting,
      child: Scaffold(
        appBar: BrandAppBar(
            title: 'Hapus Akun',
            onBack: _deleting ? null : () => popOrGo(context, '/home')),
        body: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Text('Akunmu akan dihapus permanen', style: Brand.title(22)),
              const SizedBox(height: 8),
              Text('Datanya tidak bisa dikembalikan.', style: Brand.text(15)),
              const SizedBox(height: 20),
              BrandCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Yang dihapus', style: Brand.title(16)),
                    const SizedBox(height: 8),
                    const _Point('Data akun, data studi, dan foto'),
                    const _Point('Hasil Kenali Diri dan rencana karier'),
                    const _Point('Kegiatan, portofolio, dan CV'),
                    _Point(running
                        ? 'Paket ${plan!.planName} yang aktif sampai '
                            '${indoDate(until.toLocal())}, token, dan poin, tanpa '
                            'pengembalian dana'
                        : 'Token dan poin yang tersisa, tanpa pengembalian '
                            'dana'),
                    const SizedBox(height: 16),
                    Text('Yang tetap disimpan', style: Brand.title(16)),
                    const SizedBox(height: 8),
                    const _Point(
                        'Catatan pembelian selama 10 tahun untuk pembukuan, '
                        'tanpa nama dan emailmu'),
                    const _Point(
                        'Kode acak yang dibuat dari emailmu, selama 1 bulan. '
                        'Kalau kamu mendaftar lagi dalam waktu itu, uji coba '
                        'gratismu 7 hari, bukan 30 hari'),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const ExcludeSemantics(
                  child: AuthLabel('Ketik $_word untuk melanjutkan')),
              Semantics(
                label: 'Ketik $_word untuk melanjutkan',
                child: TextField(
                  controller: _confirm,
                  enabled: !_deleting,
                  autocorrect: false,
                  enableSuggestions: false,
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.done,
                  style: Brand.text(15, color: Brand.ink),
                  decoration:
                      authInputDecoration('').copyWith(errorText: _fieldError),
                  onChanged: (_) {
                    if (_fieldError != null) setState(() => _fieldError = null);
                  },
                ),
              ),
              if (_failure != null) ...[
                const SizedBox(height: 16),
                Semantics(
                  liveRegion: true,
                  child: Text(_failure!.message,
                      style: Brand.text(14, color: AuthColors.error)),
                ),
                if (_failure!.unpaidBill)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => context.push('/club/transactions'),
                      child: const Text('Buka Riwayat Transaksi'),
                    ),
                  ),
              ],
              const SizedBox(height: 24),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: ElevatedButton(
                  onPressed: _deleting ? null : _delete,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AuthColors.error,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: AuthColors.error,
                    disabledForegroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size(double.infinity, 52),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(Brand.buttonRadius)),
                    textStyle: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 15,
                        fontWeight: FontWeight.w600),
                  ),
                  child: Text(
                      _deleting ? 'Menghapus akun…' : 'Hapus Akun Permanen',
                      textAlign: TextAlign.center),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Point extends StatelessWidget {
  const _Point(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: 8, right: 10),
            child: Container(
                width: 5,
                height: 5,
                decoration: const BoxDecoration(
                    color: Brand.body, shape: BoxShape.circle)),
          ),
          Expanded(child: Text(text, style: Brand.text(14))),
        ]),
      );
}
