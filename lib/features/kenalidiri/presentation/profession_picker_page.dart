import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/career_profile_api.dart';
import 'kenali_flow.dart';
import 'kenali_widgets.dart';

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
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: kdAppBar(context, 'PROFESI TARGET', fallback: '/kenali/info'),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Pilih profesi yang ingin kamu cek kecocokannya. Tesnya RIASEC saja dan gratis.',
                  style: TextStyle(fontSize: 14, height: 1.5, color: kdBody),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _query,
                  onChanged: _onChanged,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Cari profesi digital…',
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: _list()),
          KdBottomBar(children: [
            if (_picked != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('Dipilih: ${_picked!.name}',
                    style: const TextStyle(fontSize: 13, color: kdBody)),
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
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Profesi tidak ditemukan. Coba kata kunci lain.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: kdBody),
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
        final selected = _picked?.id == p.id;
        return Semantics(
          inMutuallyExclusiveGroup: true,
          checked: selected,
          button: true,
          child: Material(
            color: selected ? const Color(0xFFEFF6FF) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _starting ? null : () => setState(() => _picked = p),
              child: Container(
                constraints: const BoxConstraints(minHeight: 56),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: selected ? kdBlue : kdLine,
                      width: selected ? 1.5 : 1),
                ),
                child: Row(
                  children: [
                    Icon(
                      selected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      color: selected ? kdBlue : kdMuted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.name,
                              style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: kdInk)),
                          if ((p.category ?? '').isNotEmpty)
                            Text(p.category!,
                                style: const TextStyle(
                                    fontSize: 13, color: kdMuted)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
