import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../club/data/club_repository.dart';
import '../../club/presentation/membership_widgets.dart';
import '../../auth/data/auth_service.dart';
import '../../persona/data/persona_repository.dart';
import '../../persona/domain/persona_models.dart';
import '../../persona/presentation/providers/persona_provider.dart';
import '../../profil_studi/study_profile.dart';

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
    // Persona dan status misi akun ini tidak boleh terbawa ke akun yang
    // masuk berikutnya di perangkat yang sama.
    ref.invalidate(personaProvider);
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

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
      children: [
        _ProfileHeader(
          name: text('username') ?? 'Sobat REXTRA',
          email: text('email'),
          persona: persona,
          membership: membership,
        ),
        const SizedBox(height: 16),
        _ShortcutCard(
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
        const SizedBox(height: 16),
        _InfoCard(rows: [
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
        if (study.complete != null) ...[
          const SizedBox(height: 16),
          _ShortcutCard(
            icon: Icons.edit_rounded,
            title: study.complete! ? 'Ubah Data Studi' : 'Lengkapi Profil',
            subtitle: study.complete!
                ? 'Status, institusi, dan semester atau kelas'
                : 'Pilih tujuanmu supaya Beranda menyesuaikan',
            onTap: _editStudy,
          ),
        ],
        if (_personaStatus != null && !_personaStatus!.isComplete) ...[
          const SizedBox(height: 16),
          _MissionReminderCard(status: _personaStatus!),
        ],
        const SizedBox(height: 16),
        _ShortcutCard(
          icon: Icons.flag_rounded,
          title: 'Rencana Karier',
          subtitle: 'Susun tujuan dan langkah kariermu',
          onTap: () => context.push('/rencana-karier'),
        ),
        const SizedBox(height: 16),
        _ShortcutCard(
          icon: Icons.link_rounded,
          title: 'Tautan Profesional',
          subtitle: 'GitHub, LinkedIn, portofolio, dan akun lain untuk CV',
          onTap: () => context.push('/profil/tautan'),
        ),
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
                  borderRadius: BorderRadius.circular(12)),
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
      {required this.name, this.email, this.persona, this.membership});
  final String name;
  final String? email;
  final PersonaType? persona;
  final MembershipStatus? membership;

  @override
  Widget build(BuildContext context) {
    // Latar mengikuti warna paket (teks putih ≥4,5:1 di semua paket);
    // biru REXTRA selama status belum diketahui.
    final colors = membership == null
        ? const [Color(0xFF015DFC), Color(0xFF20D4E2)]
        : planStyle(membership!.planName).bar;
    return Container(
      key: const Key('profile-header'),
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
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
          // Cincin putih supaya bingkai paket tetap terlihat di latar
          // yang warnanya sama.
          Container(
            padding: const EdgeInsets.all(2),
            decoration: const BoxDecoration(
                color: Colors.white, shape: BoxShape.circle),
            child: MembershipAvatar(status: membership, size: 64, circle: true),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.white)),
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

/// Pintasan ke fitur lain, bergaya sama dengan kartu info.
class _ShortcutCard extends StatelessWidget {
  const _ShortcutCard({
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
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE4E7EE)),
      ),
      child: ListTile(
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        contentPadding: const EdgeInsets.fromLTRB(16, 6, 10, 6),
        leading: leading ??
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF1FF),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: const Color(0xFF0057FF)),
            ),
        title: Text(title,
            style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1B1B1F))),
        subtitle: Text(subtitle,
            style: const TextStyle(
                fontFamily: 'Poppins', fontSize: 12, color: Color(0xFF6B6B74))),
        trailing:
            const Icon(Icons.chevron_right_rounded, color: Color(0xFF9AA0A9)),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.rows});
  final List<(IconData, String, String)> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE4E7EE)),
        boxShadow: const [
          BoxShadow(
              color: Color(0x12102A5C), blurRadius: 16, offset: Offset(0, 6)),
        ],
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, indent: 58, color: Color(0xFFEEF0F3)),
            ListTile(
              leading: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF1FF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child:
                    Icon(rows[i].$1, size: 18, color: const Color(0xFF0057FF)),
              ),
              title: Text(rows[i].$2,
                  style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      color: Color(0xFF6B6B74))),
              subtitle: Text(rows[i].$3,
                  style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1B1B1F))),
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

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF1FF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFBDD9FF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.flag_rounded, color: Color(0xFF0057FF)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Misi Wajib Persona $_personaLabel',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${status.completedMissions} dari ${status.totalMissions} misi wajib terselesaikan',
            style: const TextStyle(color: Color(0xFF4B5563), fontSize: 13),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: const Color(0xFFCFE0FF),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(Color(0xFF0057FF)),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => context.go('/persona/result'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0057FF),
                foregroundColor: Colors.white,
                elevation: 0,
                side: BorderSide.none,
                minimumSize: const Size.fromHeight(44),
                textStyle: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    fontWeight: FontWeight.w600),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Lanjutkan Misi',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
