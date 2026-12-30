import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../../core/widgets/select_fields.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../auth/presentation/widgets/form_scroll.dart';
import '../data/portfolio_repository.dart';

/// Semester yang bisa dipilih; sama dengan batas di backend (1–14).
final portfolioSemesterOptions = List<int>.generate(14, (i) => i + 1);

/// Tambah Portofolio: pilih semester dan statusnya.
class AddSemesterPage extends ConsumerStatefulWidget {
  const AddSemesterPage({super.key, this.returnCreated = false});

  /// Kembali ke halaman sebelumnya dengan semester yang dibuat, misalnya ke
  /// formulir Simpan ke Portofolio dari Eksplorasi.
  final bool returnCreated;

  @override
  ConsumerState<AddSemesterPage> createState() => _AddSemesterPageState();
}

class _AddSemesterPageState extends ConsumerState<AddSemesterPage> {
  final _formKey = GlobalKey<FormState>();
  int? semester;
  SemesterStatus? status;
  bool saving = false;
  String? error;

  Future<void> _save() async {
    if (!validateAndReveal(_formKey)) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final created = await ref
          .read(portfolioRepositoryProvider)
          .createSemester(semester!, status!);
      if (!mounted) return;
      markPortfolioChanged(ref);
      if (widget.returnCreated) {
        context.pop(created);
      } else {
        context.pushReplacement('/portofolio/semester/${created.id}');
      }
    } on PortfolioException catch (e) {
      if (!mounted) return;
      setState(() {
        saving = false;
        error = e.message.contains('already exist')
            ? 'Semester ini sudah ada di portofolio kamu.'
            : e.message;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          saving = false;
          error = 'Gagal menyimpan: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AuthAppBar(
          title: 'Tambah Portofolio', onBack: () => popOrGo(context, '/home')),
      body: SafeArea(
        top: false,
        child: Form(
          key: _formKey,
          child: FormScroll(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            children: [
              const AuthLabel('Semester'),
              InlineSelectField<int>(
                fieldKey: const Key('portfolio-semester'),
                options: portfolioSemesterOptions,
                labelOf: (v) => 'Semester $v',
                hint: 'Pilih semester untuk portofolio',
                enabled: !saving,
                requiredMessage: 'Pilih semester',
                onChanged: (v) => semester = v,
              ),
              const SizedBox(height: 16),
              const AuthLabel('Status Portofolio'),
              InlineSelectField<SemesterStatus>(
                fieldKey: const Key('portfolio-status'),
                options: SemesterStatus.values,
                labelOf: (v) => v.label,
                hint: 'Pilih status portofolio',
                enabled: !saving,
                requiredMessage: 'Pilih status portofolio',
                onChanged: (v) => status = v,
              ),
              if (error != null) ...[
                const SizedBox(height: 16),
                Text(error!,
                    style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13,
                        color: AuthColors.error)),
              ],
              const SizedBox(height: 28),
              AuthPrimaryButton(
                  label: 'Simpan', loading: saving, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}
