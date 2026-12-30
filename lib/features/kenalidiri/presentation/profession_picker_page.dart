import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/career_profile_api.dart';
import 'kenali_flow.dart';
import 'kenali_widgets.dart';
import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../auth/presentation/widgets/auth_kit.dart';

/// Fit-check mode: pick the target profession, then take RIASEC.
class ProfessionPickerPage extends ConsumerStatefulWidget {
  const ProfessionPickerPage({super.key});

  @override
  ConsumerState<ProfessionPickerPage> createState() =>
      _ProfessionPickerPageState();
}

class _ProfessionPickerPageState extends ConsumerState<ProfessionPickerPage> {
  final _query = TextEditingController();
  Timer? _debounce;
  int _seq = 0;
  bool _loading = true;
  String? _error;
  List<ProfessionOption> _results = const [];
  ProfessionOption? _picked;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _search('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _search(q));
  }

  Future<void> _search(String q) async {
    final seq = ++_seq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await ref.read(careerProfileApiProvider).searchProfessions(q);
      if (!mounted || seq != _seq) return;
      setState(() {
        _results = r;
        _loading = false;
      });
    } on KenaliError catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    }
  }

  Future<void> _start() async {
    final p = _picked;
    if (p == null || _starting) return;
    await startCareerTest(context, ref, (api) => api.startFitCheck(p.id),
        onBusy: (b) => mounted ? setState(() => _starting = b) : null);
    if (mounted) setState(() => _starting = false);
  }

  @override
  Widget build(BuildContext context) {
    // Layar pendek dengan keyboard terbuka: sisakan ruang untuk hasilnya.
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      appBar: kdAppBar(context, 'Profesi Target', fallback: '/kenali/info'),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!typing) ...[
                  Text(
                    'Pilih profesi yang ingin kamu cek kecocokannya. Tesnya RIASEC saja dan gratis.',
                    style: Brand.text(14),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: _query,
                  onChanged: _onChanged,
                  textInputAction: TextInputAction.search,
                  decoration: authInputDecoration('Cari profesi digital…')
                      .copyWith(
                          prefixIcon: const Icon(Icons.search_rounded,
                              color: Brand.body)),
                ),
              ],
            ),
          ),
          Expanded(child: _list()),
          KdBottomBar(children: [
            if (_picked != null && !typing)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('Dipilih: ${_picked!.name}',
                    textAlign: TextAlign.center,
                    style: Brand.text(13, color: Brand.ink)),
              ),
            KdButton(
              label: 'Mulai Tes',
              busy: _starting,
              onPressed: _picked == null ? null : _start,
            ),
          ]),
        ],
      ),
    );
  }

  Widget _list() {
    if (_loading && _results.isEmpty) return const KdLoading();
    if (_error != null) {
      return KdErrorView(message: _error!, onRetry: () => _search(_query.text));
    }
    if (_results.isEmpty) {
      return const Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(24),
          child: RexiMessage(
            pose: RexiPose.kosong,
            title: 'Profesi tidak ditemukan',
            message: 'Coba kata kunci lain.',
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      itemCount: _results.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final p = _results[i];
        return KdOption(
          title: p.name,
          detail: (p.category ?? '').isEmpty ? null : p.category,
          selected: _picked?.id == p.id,
          onTap: _starting ? null : () => setState(() => _picked = p),
        );
      },
    );
  }
}
