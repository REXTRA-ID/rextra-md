import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/api_errors.dart';
import '../data/models/career_profile_models.dart';
import '../kenalidiri_controller.dart';

/// Bottom sheet that redeems a REXTRA access code for tokens. Returns the
/// result when a code was used, null when the sheet was closed. On success a
/// snackbar with the new balance is shown.
Future<RedeemResult?> showAccessCodeSheet(BuildContext context,
    {int? required}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final result = await showModalBottomSheet<RedeemResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _AccessCodeSheet(required: required),
  );
  if (result != null) {
    messenger?.showSnackBar(
      SnackBar(content: Text(redeemSuccessMessage(result))),
    );
  }
  return result;
}

class _AccessCodeSheet extends ConsumerStatefulWidget {
  final int? required;
  const _AccessCodeSheet({this.required});

  @override
  ConsumerState<_AccessCodeSheet> createState() => _AccessCodeSheetState();
}

class _AccessCodeSheetState extends ConsumerState<_AccessCodeSheet> {
  final _code = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _code.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_sending || _code.text.trim().isEmpty) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final r = await ref.read(kenaliDiriProvider.notifier).redeem(_code.text);
      if (mounted) Navigator.of(context).pop(r);
    } on KenaliError catch (e) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final need = widget.required;
    final canSend = !_sending && _code.text.trim().isNotEmpty;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (need != null) ...[
                // Figma 6742:93447 "Token Tidak Mencukupi".
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Image.asset(
                    'assets/images/kenali_diri/berbagaibannerrextra-032.png',
                    height: 150,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Tambah token',
                      style:
                          TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                need == null
                    ? 'Masukkan kode akses dari REXTRA.'
                    : 'Dibutuhkan $need token untuk melanjutkan. '
                        'Masukkan kode akses dari REXTRA.',
                style: const TextStyle(
                    fontSize: 15, height: 1.5, color: Color(0xFF374151)),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _code,
                autofocus: true,
                enabled: !_sending,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Kode akses',
                  hintText: 'REXTRA-XXXX-XXXX-XXXX',
                  errorText: _error,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 56,
                child: ElevatedButton(
                  onPressed: canSend ? _submit : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1450E3),
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: const Color(0xFFE5E7EB),
                    disabledForegroundColor: const Color(0xFF4B5563),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: _sending
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.5, color: Color(0xFF1450E3)),
                        )
                      : const Text(
                          'Pakai Kode',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: _sending
                    ? null
                    : () {
                        final router = GoRouter.of(context);
                        Navigator.of(context).pop();
                        router.push('/token');
                      },
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF1450E3),
                  minimumSize: const Size.fromHeight(44),
                ),
                child: const Text('Tidak punya kode? Beli token',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
