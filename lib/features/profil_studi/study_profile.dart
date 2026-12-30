/// Siapa penggunanya dan tujuan yang menyertainya. Menentukan kolom di
/// Lengkapi Profil dan kartu ajakan di Beranda.
enum StudyKind {
  mahasiswa('Mahasiswa', 'Ingin mencari kerja'),
  sma('Siswa SMA/MA', 'Ingin mencari jurusan kuliah'),
  smk('Siswa SMK', 'Ingin lanjut kerja');

  const StudyKind(this.label, this.goal);
  final String label;
  final String goal;

  bool get isStudent => this != mahasiswa;

  /// Kelas yang bisa dipilih; sebagian program SMK berjalan empat tahun.
  List<int> get grades => switch (this) {
        mahasiswa => const [],
        sma => const [10, 11, 12],
        smk => const [10, 11, 12, 13],
      };
}

/// Pilihan jurusan SMA/MA. Kurikulum Merdeka tidak punya penjurusan.
const smaMajors = ['IPA', 'IPS', 'Bahasa', 'Keagamaan', noSmaMajor];
const noSmaMajor = 'Belum ada penjurusan';

const maxSemester = 14;

/// Data studi dari `personal_info` di `/auth/me`.
class StudyProfile {
  const StudyProfile(
      {this.kind,
      this.institution = '',
      this.semester,
      this.grade,
      this.major = '',
      this.complete});

  /// Null: belum memilih, atau baru menjawab "Siswa" saat mendaftar.
  final StudyKind? kind;
  final String institution;
  final int? semester;
  final int? grade;
  final String major;

  /// Null bila server belum mengenal data studi; jangan menagih pengguna.
  final bool? complete;

  factory StudyProfile.fromInfo(Map<dynamic, dynamic> info) {
    int? number(String key) => (info[key] as num?)?.toInt();
    return StudyProfile(
      kind: switch ((info['study_status'], info['school_type'])) {
        ('mahasiswa', _) => StudyKind.mahasiswa,
        ('siswa', 'sma') => StudyKind.sma,
        ('siswa', 'smk') => StudyKind.smk,
        _ => null,
      },
      institution: info['institution'] as String? ?? '',
      semester: number('semester'),
      grade: number('grade'),
      major: info['major'] as String? ?? '',
      complete: info['study_complete'] as bool?,
    );
  }

  /// Dari balasan `/auth/me` utuh; kosong bila bentuknya tidak dikenal.
  factory StudyProfile.fromMe(Object? body) {
    final data = body is Map ? body['data'] : null;
    final info = data is Map ? data['personal_info'] : null;
    return info is Map ? StudyProfile.fromInfo(info) : const StudyProfile();
  }

  Map<String, dynamic> toRequest() => {
        'study_status': kind!.isStudent ? 'siswa' : 'mahasiswa',
        'institution': institution,
        if (kind!.isStudent) ...{
          'school_type': kind!.name,
          'grade': grade,
          'major': major,
        } else
          'semester': semester,
      };
}
