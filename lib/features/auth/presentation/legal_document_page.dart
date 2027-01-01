import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../../core/config/env.dart';
import '../../../core/utils/external_link.dart';

/// Nama berkasnya di assets/legal. Teksnya disalin dari website dengan
/// tool/salin_legal.py; jangan diubah di sini.
enum LegalDocument {
  syarat('Syarat dan Ketentuan'),
  privasi('Kebijakan Privasi');

  const LegalDocument(this.title);
  final String title;
}

Future<bool> _launch(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

/// Syarat dan Ketentuan atau Kebijakan Privasi, tersimpan di aplikasi supaya
/// bisa dibaca sebelum punya akun dan tanpa sambungan.
class LegalDocumentPage extends StatefulWidget {
  const LegalDocumentPage(
      {super.key, required this.document, this.openExternal = _launch});

  final LegalDocument document;
  final OpenExternal openExternal;

  static Future<void> open(BuildContext context, LegalDocument document,
          {OpenExternal openExternal = _launch}) =>
      Navigator.of(context).push(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) =>
            LegalDocumentPage(document: document, openExternal: openExternal),
      ));

  @override
  State<LegalDocumentPage> createState() => _LegalDocumentPageState();
}

class _LegalDocumentPageState extends State<LegalDocumentPage> {
  Map<String, dynamic>? _data;
  final _anchors = <String, GlobalKey>{};
  final _taps = <String, TapGestureRecognizer>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final t in _taps.values) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final text = await rootBundle
        .loadString('assets/legal/${widget.document.name}.json', cache: false);
    if (!mounted) return;
    setState(() => _data = jsonDecode(text) as Map<String, dynamic>);
  }

  Future<void> _follow(String to) async {
    if (to.startsWith('#')) {
      final target = _anchors[to.substring(1)]?.currentContext;
      if (target != null) {
        await Scrollable.ensureVisible(target,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic);
      }
      return;
    }
    for (final d in LegalDocument.values) {
      if (to == '/${d.name}') {
        return LegalDocumentPage.open(context, d,
            openExternal: widget.openExternal);
      }
    }
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      // Alamat tanpa domain (Hapus akun) dilayani server REXTRA.
      opened = await widget.openExternal(Uri.parse(Env.baseUrl).resolve(to));
    } on PlatformException {
      // Ditangani di bawah.
    }
    if (!opened) {
      messenger.showSnackBar(
          const SnackBar(content: Text('Tautan belum bisa dibuka.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Scaffold(
      appBar: BrandAppBar(
        title: widget.document.title,
        backIcon: Icons.close_rounded,
        backTooltip: 'Tutup',
        onBack: () => Navigator.of(context).pop(),
      ),
      body: data == null
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _text(data['berlaku'], size: 13),
                  const SizedBox(height: 10),
                  _text(data['pembuka']),
                  const SizedBox(height: 18),
                  BrandCard(
                    flat: true,
                    color: Brand.tint,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _heading('Intinya', 16),
                        for (final line in data['intinya'] as List)
                          _bullet([
                            {'t': line}
                          ]),
                      ],
                    ),
                  ),
                  for (final s in (data['bagian'] as List).cast<Map>())
                    _section(s),
                ],
              ),
            ),
    );
  }

  Widget _section(Map section) => Column(
        key: _anchors.putIfAbsent(section['id'] as String, GlobalKey.new),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 28),
          _heading(section['judul'] as String, 18),
          for (final b in (section['isi'] as List).cast<Map>())
            switch (b['jenis']) {
              'h3' => Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: _heading(
                      (b['teks'] as List).map((p) => p['t']).join(), 15)),
              'li' => _bullet(b['teks']),
              'dt' => Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: _text(b['teks'],
                      color: Brand.ink, weight: FontWeight.w600)),
              'dd' => Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: _text(b['teks'])),
              _ => Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: _text(b['teks'])),
            },
        ],
      );

  Widget _heading(String text, double size) =>
      Semantics(header: true, child: Text(text, style: Brand.title(size)));

  Widget _bullet(Object? runs) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: 8, right: 10),
            child: Container(
                width: 5,
                height: 5,
                decoration: const BoxDecoration(
                    color: Brand.blue, shape: BoxShape.circle)),
          ),
          Expanded(child: _text(runs)),
        ]),
      );

  Widget _text(Object? runs,
          {double size = 14.5,
          Color color = Brand.body,
          FontWeight weight = FontWeight.w400}) =>
      Text.rich(
        TextSpan(children: [
          for (final r in (runs as List).cast<Map>())
            TextSpan(
              text: r['t'] as String,
              recognizer: r['ke'] == null
                  ? null
                  : _taps.putIfAbsent(
                      r['ke'] as String,
                      () => TapGestureRecognizer()
                        ..onTap = () => _follow(r['ke'] as String)),
              style: TextStyle(
                color: r['ke'] != null
                    ? Brand.blue
                    : r['tebal'] == true
                        ? Brand.ink
                        : null,
                decoration: r['ke'] != null ? TextDecoration.underline : null,
                fontWeight: r['tebal'] == true ? FontWeight.w600 : null,
                // Isian yang belum diputuskan pemilik harus terlihat jelas.
                backgroundColor:
                    r['kosong'] == true ? const Color(0xFFFFE8A3) : null,
              ),
            ),
        ]),
        style: Brand.text(size, color: color, weight: weight),
      );
}
