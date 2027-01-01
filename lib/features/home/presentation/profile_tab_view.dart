import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../../core/utils/rupiah.dart';
import '../../club/data/club_repository.dart';
import '../../club/presentation/membership_widgets.dart';
import '../../auth/data/auth_service.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../foto_profil/profile_photo.dart';
import '../../notifikasi/push_widgets.dart';
import '../../persona/data/persona_repository.dart';
import '../../persona/domain/persona_models.dart';
import '../../kenalidiri/kenalidiri_controller.dart';
import '../../profil_studi/study_profile.dart';
import '../../club/data/checkout_repository.dart';

/// Konten tab "Profil" di halaman Home — menampilkan info akun
/// dan satu-satunya jalan resmi untuk keluar dari sesi login.
class ProfileTabView extends ConsumerStatefulWidget {
  const ProfileTabView(
      {super.key, this.auth, this.personaRepo, this.onStudyChanged});

  /// Dipanggil setelah data studi disimpan, agar Beranda ikut diperbarui.
  final VoidCallback? onStudyChanged;

  /// Untuk tes; tanpa ini memakai layanan biasa.
  final AuthService? auth;
  final PersonaRepository? personaRepo;

  @override
  ConsumerState<ProfileTabView> createState() => _ProfileTabViewState();
}

class _ProfileTabViewState extends ConsumerState<ProfileTabView> {
  late final AuthService _auth = widget.auth ?? AuthService();
  late final PersonaRepository _personaRepo =
      widget.personaRepo ?? PersonaRepository();
  Map<String, dynamic>? _personalInfo;
  PersonaStatus? _personaStatus;
  bool _loading = true;
  bool _loggingOut = false;

  @override
  void initState() {
    super.initState();
    _loadMe();
    _loadPersona();
  }

  Future<void> _loadMe() async {
    try {
      final res = await _auth.me();
      final data = res['data'];
      if (data is Map<String, dynamic>) {
        _personalInfo = data['personal_info'] as Map<String, dynamic>?;
      }
    } catch (_) {
      // biarkan null, tampilkan seadanya
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadPersona() async {
    try {
      final status = await _personaRepo.getPersona();
      if (mounted) setState(() => _personaStatus = status);
    } catch (_) {
      // biarkan null, kartu pengingat misi cukup disembunyikan
    }
  }

  Future<void> _editStudy() async {
    final saved = await context.push<bool>('/profil/lengkapi');
    if (saved != true || !mounted) return;
    widget.onStudyChanged?.call();
    await _loadMe();
  }

  Future<void> _logout() async {
    setState(() => _loggingOut = true);
    forgetAccount(ref);
    try {
      await _auth.logout();
    } catch (_) {
      // tetap lanjut keluar walau request logout ke server gagal,
      // token lokal sudah pasti dihapus oleh AuthService.logout().
    } finally {
      if (mounted) context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    String? text(String key) {
      final v = _personalInfo?[key];
      return v is String && v.trim().isNotEmpty ? v.trim() : null;
    }

    final study = StudyProfile.fromInfo(_personalInfo ?? const {});
    final persona = _personaStatus?.type;
    final membership = ref.watch(membershipStatusProvider).valueOrNull;
    final tokens = ref.watch(tokenBalanceProvider).valueOrNull;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      children: [
        _ProfileHeader(
          name: text('username') ?? 'Sobat REXTRA',
          email: text('email'),
          persona: persona,
          membership: membership,
          photo: ref.watch(profilePhotoProvider).photo,
        ),
        const SizedBox(height: 16),
        BrandCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              _Row(
                icon: Icons.workspace_premium_rounded,
                leading: membership == null
                    ? null
                    : Image.asset(planStyle(membership.planName).emblem,
                        width: 34, height: 34, excludeFromSemantics: true),
                title: 'Rextra Club',
                subtitle: membership == null
                    ? 'Lihat status dan hak akses paketmu'
                    : membershipLabel(membership),
                onTap: () => context.push('/club/status'),
              ),
              const _RowDivider(),
              _Row(
                icon: Icons.toll_rounded,
                leading: const TokenIcon(size: 34),
                title: 'Token Rextra',
                subtitle: tokens == null
                    ? 'Lihat saldo dan beli token'
                    : 'Saldo kamu ${thousands(tokens)} token',
                onTap: () => context.push('/token'),
              ),
            ])),
        const SizedBox(height: 16),
        if (_personaStatus != null && !_personaStatus!.isComplete) ...[
          _MissionReminderCard(status: _personaStatus!),
          const SizedBox(height: 16),
        ],
        _InfoCard(
            onEdit: study.complete == null ? null : _editStudy,
            complete: study.complete ?? false,
            rows: [
              if (text('phone_number') != null)
                (Icons.phone_rounded, 'Nomor HP', text('phone_number')!),
              if (text('institution') != null)
                (Icons.school_rounded, 'Institusi', text('institution')!),
              if (study.kind != null)
                (Icons.badge_rounded, 'Status', study.kind!.label),
              if (study.semester != null)
                (
                  Icons.calendar_month_rounded,
                  'Studi',
                  'Semester ${study.semester}'
                )
              else if (study.grade != null)
                (
                  Icons.calendar_month_rounded,
                  'Studi',
                  'Kelas ${study.grade} · ${study.major}'
                ),
            ]),
        const SizedBox(height: 16),
        BrandCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            _Row(
              icon: Icons.flag_rounded,
              title: 'Rencana Karier',
              subtitle: 'Susun tujuan dan langkah kariermu',
              onTap: () => context.push('/rencana-karier'),
            ),
            const _RowDivider(),
            _Row(
              icon: Icons.link_rounded,
              title: 'Tautan Profesional',
              subtitle: 'GitHub, LinkedIn, portofolio, dan akun lain untuk CV',
              onTap: () => context.push('/profil/tautan'),
            ),
            const _RowDivider(),
            _Row(
              icon: Icons.privacy_tip_rounded,
              title: 'Fitur AI dan datamu',
              subtitle: 'Lihat data yang dikirim dan atur persetujuanmu',
              onTap: () => context.push('/profil/ai'),
            ),
            const _RowDivider(),
            _Row(
              icon: Icons.menu_book_rounded,
              title: 'Panduan Rexi',
              subtitle: 'Penjelasan tiap fitur, paket, dan token',
              onTap: () => context.push('/profil/panduan'),
            ),
          ]),
        ),
        const PushSwitchCard(),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: OutlinedButton.icon(
            onPressed: _loggingOut ? null : _logout,
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFD92D20),
              side: const BorderSide(color: Color(0xFFF4C7C3)),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              textStyle: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 15,
                  fontWeight: FontWeight.w600),
            ),
            icon: _loggingOut
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.logout_rounded, size: 20),
            label: const Text('Keluar'),
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: TextButton(
            onPressed:
                _loggingOut ? null : () => context.push('/profil/hapus-akun'),
            style: TextButton.styleFrom(
                foregroundColor: Brand.body,
                minimumSize: const Size(48, 48),
                textStyle: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    fontWeight: FontWeight.w500)),
            child: const Text('Hapus Akun'),
          ),
        ),
      ],
    );
  }
}

String personaLabel(PersonaType t) => switch (t) {
      PersonaType.pathfinder => 'Pathfinder',
      PersonaType.builder => 'Builder',
      PersonaType.achiever => 'Achiever',
    };

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader(
      {required this.name,
      this.email,
      this.persona,
      this.membership,
      this.photo});
  final String name;
  final String? email;
  final PersonaType? persona;
  final MembershipStatus? membership;
  final Uint8List? photo;

  @override
  Widget build(BuildContext context) {
    // Latar mengikuti warna paket (teks putih ≥4,5:1 di semua paket);
    // biru REXTRA selama status belum diketahui.
    final colors = membership == null
        ? Brand.pill.colors
        : planStyle(membership!.planName).bar;
    return Container(
      key: const Key('profile-header'),
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        boxShadow: [
          BoxShadow(
              color: colors.first.withValues(alpha: 0.22),
              blurRadius: 22,
              offset: const Offset(0, 10)),
        ],
      ),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: 'Ubah foto profil',
            excludeSemantics: true,
            onTap: () => context.push('/profil/foto'),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                key: const Key('profile-photo-edit'),
                onTap: () => context.push('/profil/foto'),
                borderRadius: BorderRadius.circular(18),
                child: Column(children: [
                  // Cincin putih supaya bingkai paket tetap terlihat di latar
                  // yang warnanya sama.
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                        color: Colors.white, shape: BoxShape.circle),
                    child: MembershipAvatar(
                        status: membership,
                        size: 64,
                        circle: true,
                        photo: photo),
                  ),
                  const SizedBox(height: 8),
                  // Selebar avatar: teks besar turun baris, bukan melebar.
                  SizedBox(
                    width: 68,
                    child: Text('Ubah foto',
                        textAlign: TextAlign.center,
                        style: Brand.text(12,
                            color: Colors.white, weight: FontWeight.w600)),
                  ),
                ]),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Brand.title(19, color: Colors.white)),
                if (email != null) ...[
                  const SizedBox(height: 2),
                  Text(email!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 13,
                          color: Colors.white)),
                ],
                if (persona != null || membership != null) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (persona != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.auto_awesome_rounded,
                                  size: 14, color: Color(0xFF0057FF)),
                              const SizedBox(width: 4),
                              Text(personaLabel(persona!),
                                  style: const TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF0057FF))),
                            ],
                          ),
                        ),
                      if (membership != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: MembershipPlanTag(status: membership!),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Satu baris di kartu Profil: pintasan bila ada [onTap].
class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.leading,
  });
  final IconData icon;

  /// Pengganti ikon bawaan, misalnya emblem paket.
  final Widget? leading;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Brand.cardRadius),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(children: [
            SizedBox(
                width: 42,
                child: Center(
                    child: leading ?? BrandIconTile(icon: icon, size: 42))),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: Brand.text(15,
                          color: Brand.ink, weight: FontWeight.w600)),
                  Text(subtitle, style: Brand.text(12.5)),
                ],
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right_rounded, color: Brand.blue),
          ]),
        ),
      );
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();
  @override
  Widget build(BuildContext context) =>
      const Divider(height: 1, indent: 72, endIndent: 16, color: Brand.line);
}

/// Data akun dan studi, dengan jalan mengubahnya di baris terakhir.
class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.rows, required this.complete, this.onEdit});
  final List<(IconData, String, String)> rows;
  final bool complete;

  /// Null bila server belum mengenal data studi.
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty && onEdit == null) return const SizedBox.shrink();
    return BrandCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (i, (icon, label, value)) in rows.indexed) ...[
            if (i > 0) const _RowDivider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(children: [
                BrandIconTile(icon: icon, size: 42),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: Brand.text(12.5)),
                      Text(value,
                          style: Brand.text(15,
                              color: Brand.ink, weight: FontWeight.w600)),
                    ],
                  ),
                ),
              ]),
            ),
          ],
          if (onEdit != null) ...[
            if (rows.isNotEmpty) const _RowDivider(),
            _Row(
              icon: Icons.edit_rounded,
              title: complete ? 'Ubah Data Studi' : 'Lengkapi Profil',
              subtitle: complete
                  ? 'Status, institusi, dan semester atau kelas'
                  : 'Pilih tujuanmu supaya Beranda menyesuaikan',
              onTap: onEdit!,
            ),
          ],
        ],
      ),
    );
  }
}

/// Kartu pengingat misi wajib persona yang belum diselesaikan, ditampilkan
/// di halaman Profil selama masih ada misi yang tersisa.
class _MissionReminderCard extends StatelessWidget {
  final PersonaStatus status;
  const _MissionReminderCard({required this.status});

  String get _personaLabel => personaLabel(status.type);

  @override
  Widget build(BuildContext context) {
    final progress = status.totalMissions == 0
        ? 0.0
        : status.completedMissions / status.totalMissions;

    return BrandCard(
      flat: true,
      color: Brand.ice,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (brandRoomy(context)) ...[
                const Rexi(RexiPose.tangga, height: 76),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Misi Wajib Persona $_personaLabel',
                        style: Brand.title(16)),
                    const SizedBox(height: 4),
                    Text(
                        '${status.completedMissions} dari '
                        '${status.totalMissions} misi wajib terselesaikan',
                        style: Brand.text(13)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: Colors.white,
              valueColor: const AlwaysStoppedAnimation<Color>(Brand.blue),
            ),
          ),
          const SizedBox(height: 14),
          AuthPrimaryButton(
              label: 'Lanjutkan Misi',
              onPressed: () => context.go('/persona/result')),
        ],
      ),
    );
  }
}
