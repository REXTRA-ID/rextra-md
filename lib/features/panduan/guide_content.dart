import '../../core/brand/brand_widgets.dart';
import '../cv/domain/cv_models.dart' show cvDraftCost;
import '../kenalidiri/presentation/personality_result_page.dart'
    show ikigaiCost;
import '../persona/domain/persona_models.dart';
import '../persona/presentation/persona_missions.dart'
    show portfolioActivitiesForMission;

/// Halaman yang punya panduan sorotan.
enum GuideId {
  beranda,
  jejakStudi,
  kenaliDiri,
  kamus,
  rencana,
  roadmap,
  portofolio,
  kegiatan,
  kalender,
  cv,
  paket,
  token,
  ringkasan,
  pembayaran,
}

/// Satu langkah sorotan. [id] dipakai untuk catatan "sudah dilihat" dan, bila
/// [target] kosong, juga nama bagian yang disorot (`GuideTarget`).
class GuideStep {
  const GuideStep(this.id, this.pose, this.title, this.body,
      {String? target, this.only})
      : target = target ?? id;
  final String id;
  final String target;
  final RexiPose pose;
  final String title;
  final String body;

  /// Hanya untuk persona ini; null untuk semua.
  final Set<PersonaType>? only;
}

const _afterPathfinder = {PersonaType.builder, PersonaType.achiever};
const _beforeAchiever = {PersonaType.pathfinder, PersonaType.builder};

/// Cerita Rexi per halaman: satu perjalanan, dengan Rexi sebagai teman jalan.
/// Jejak Studi titik berangkat, Kenali Diri kompas, Kamus tempat tujuan,
/// Rencana peta, Portofolio ransel. Setiap langkah tetap menyebut kegunaan
/// nyatanya, dan langkah pembayaran tanpa kiasan. Harga paket dan token tidak
/// ditulis di sini: kartu yang disorot sudah menampilkan harga dari server.
const guideSteps = <GuideId, List<GuideStep>>{
  GuideId.beranda: [
    GuideStep('beranda.profil', RexiPose.sapa, 'Nah, ini kamu!',
        'Perjalanan kita mulai dari sini. Tahap persona dan paketmu ada di kartu ini.'),
    GuideStep('beranda.menu', RexiPose.ide, 'Empat pintu favoritku',
        'Kenali Diri, Eksplorasi, Kalender, dan Hadiah. Nanti ketuk saja yang bikin kamu penasaran.'),
    GuideStep('beranda.navigasi', RexiPose.peta, 'Biar kita tidak tersesat',
        'Ke mana pun kita pergi, Portofolio, Cari, Kegiatan, dan Profil selalu ada di bawah sini.'),
    GuideStep('beranda.tab_profil', RexiPose.sapa, 'Kangen ceritaku?',
        'Cari aku di Profil, di Panduan Rexi. Misi, paket, dan tokenmu juga ada di sana.'),
  ],
  GuideId.jejakStudi: [
    GuideStep('studi.status', RexiPose.wisuda, 'Dari mana kita mulai?',
        'Dari pendidikanmu sekarang. Isi dulu, supaya tes Kenali Diri terbuka.'),
    GuideStep('studi.tambah', RexiPose.menulis, 'Ceritakan juga yang lain',
        'Sekolahmu sebelumnya, atau rencana studimu nanti? Catat semuanya lewat sini.'),
  ],
  GuideId.kenaliDiri: [
    GuideStep('kenali.tes', RexiPose.potensi, 'Kita cari kompasmu dulu',
        'RIASEC membaca minatmu, gratis. Ikigai lanjut mencarikan profesi yang pas, $ikigaiCost token.'),
    GuideStep('kenali.kecocokan', RexiPose.cari, 'Sudah punya incaran?',
        'Ayo kita uji! Buka kartu yang sama, pilih uji kecocokan, lalu lihat seberapa cocok kalian.',
        target: 'kenali.tes', only: _afterPathfinder),
    GuideStep('kenali.token', RexiPose.aman, 'Ini bekalmu',
        'Sebelum mulai, intip dulu paket dan sisa tokenmu di sini.'),
    GuideStep('kenali.riwayat', RexiPose.daftar, 'Hasilnya aku simpankan',
        'Lupa hasil tesmu? Buka saja di sini, kapan pun kamu mau.'),
  ],
  GuideId.kamus: [
    GuideStep('kamus.cari', RexiPose.cari, 'Mau mampir ke mana?',
        'Di sini banyak profesi digital. Ketik satu yang bikin kamu penasaran.'),
    GuideStep('kamus.kategori', RexiPose.bingung, 'Belum tahu namanya?',
        'Tidak apa-apa, kita jalan-jalan dulu. Pilih kategori yang menarik buatmu.'),
    GuideStep('kamus.profesi', RexiPose.ide, 'Yuk, masuk dan lihat',
        'Buka satu profesi untuk membaca detailnya. Ini juga salah satu misimu, lho.'),
  ],
  GuideId.rencana: [
    GuideStep('rencana.buat', RexiPose.peta, 'Saatnya menggambar peta',
        'Kamu tentukan posisi tujuannya, lalu kita susun langkah untuk sampai ke sana.'),
  ],
  GuideId.roadmap: [
    GuideStep('roadmap.kemajuan', RexiPose.tangga, 'Lihat, sudah sejauh ini',
        'Setiap langkah yang selesai, tandai, ya. Kemajuanmu akan bertambah di sini.'),
    GuideStep('roadmap.tambah', RexiPose.menulis, 'Punya jalan sendiri?',
        'Peta ini milikmu. Tambahkan langkahmu sendiri kapan saja.'),
  ],
  GuideId.portofolio: [
    GuideStep('portofolio.tambah', RexiPose.dokumen, 'Ini ransel ceritamu',
        'Organisasi, lomba, kursus: masukkan semua pengalamanmu. Aku susun rapi per semester.'),
    GuideStep('portofolio.cv', RexiPose.kunci, 'Pintu ini masih terkunci',
        'Isinya CV Generator, terbuka saat kamu jadi Achiever. Dari Builder, kuncinya minimal $portfolioActivitiesForMission kegiatan.',
        only: _beforeAchiever),
    GuideStep('portofolio.publik', RexiPose.surat, 'Ada yang ingin melihat?',
        'Bagikan portofoliomu lewat satu tautan. Isinya tetap kamu yang pilih.'),
  ],
  GuideId.kegiatan: [
    GuideStep('kegiatan.jelajah', RexiPose.peta, 'Petualangan ada di sini',
        'Lomba, magang, dan program lain menunggu di katalog. Pilih yang ingin kamu coba.'),
    GuideStep('kegiatan.tambah', RexiPose.menulis, 'Sudah mulai duluan?',
        'Hebat! Kalau kamu mendaftar di tempat lain, catat di sini supaya kita pantau bareng.'),
    GuideStep('kegiatan.saringan', RexiPose.daftar, 'Kalau sudah ramai',
        'Kegiatanmu bisa dipisahkan menurut statusnya, jadi mudah dicari.'),
  ],
  GuideId.kalender: [
    GuideStep('kalender.bulan', RexiPose.daftar, 'Jangan sampai terlewat',
        'Lihat tanggal yang bertanda? Di situ ada tenggat kegiatanmu. Ketuk untuk membukanya.'),
  ],
  GuideId.cv: [
    GuideStep('cv.buat', RexiPose.laptop, 'Kini giliran ceritamu',
        'AI merangkai datamu jadi draf CV, $cvDraftCost token per draf. Mengedit dan mengunduh ulang gratis.'),
    GuideStep('cv.foto', RexiPose.wajah, 'Rapikan kerahmu dulu',
        'Foto formal ini untuk CV Profesional. CV ATS tidak memakai foto.'),
    GuideStep('cv.riwayat', RexiPose.dokumen, 'Yang lama tidak hilang',
        'CV yang pernah kamu buat ada di sini. Buka lagi, ubah, atau unduh.'),
  ],
  GuideId.paket: [
    GuideStep('paket.durasi', RexiPose.ide, 'Mau jalan berapa lama?',
        'Pilih dulu: langganan bulanan atau tahunan.'),
    GuideStep('paket.kartu', RexiPose.cari, 'Mana yang pas buatmu?',
        'Gulir, lalu bandingkan isi dan tokennya.'),
    GuideStep('paket.pilih', RexiPose.aman, 'Tenang, belum membayar',
        'Tombol ini membuka ringkasan dulu. Kamu baru membayar setelah menekan tombol bayar di sana.'),
  ],
  GuideId.token: [
    GuideStep('token.saldo', RexiPose.aman, 'Token itu bekal kita',
        'Token dipakai saat AI membantumu, misalnya untuk Ikigai atau draf CV. Sisanya terlihat di sini.'),
    GuideStep('token.paket', RexiPose.ide, 'Bawa secukupnya saja',
        'Pilih paket yang ada, atau isi jumlahmu sendiri di bawahnya.'),
    GuideStep('token.riwayat', RexiPose.daftar, 'Catatannya ada di sini',
        'Mau mengecek pembelian atau mengambil faktur? Buka bagian ini.'),
  ],
  GuideId.ringkasan: [
    GuideStep('ringkasan.metode', RexiPose.ide, 'Mau bayar pakai apa?',
        'Pilih metode pembayaran yang kamu punya.'),
    GuideStep('ringkasan.total', RexiPose.cari, 'Kita cek bareng dulu',
        'Setelah metode dipilih, total sudah termasuk biaya layanan. Pastikan sudah benar sebelum membayar.'),
  ],
  GuideId.pembayaran: [
    GuideStep('pembayaran.rincian', RexiPose.daftar, 'Sedikit lagi!',
        'Ikuti petunjuk ini dan bayar sebelum batas waktunya habis.'),
    GuideStep('pembayaran.cek', RexiPose.terverifikasi, 'Sudah membayar?',
        'Kalau statusnya belum berubah, tekan tombol ini. Biar kita cek lagi.'),
  ],
};

/// Layar penuh: gambaran singkat dan naik persona.
class GuideSlide {
  const GuideSlide(this.pose, this.title, this.body);
  final RexiPose pose;
  final String title;
  final String body;
}

/// Catatan "sudah dilihat" untuk gambaran singkat.
const introSeenId = 'perkenalan';

const introSlides = [
  GuideSlide(RexiPose.peta, 'Ikut aku jalan-jalan, yuk',
      'Tujuannya karier impianmu. Di jalan nanti kita mengenali dirimu, menyusun rencana, mengumpulkan pengalaman, lalu menyiapkan CV.'),
  GuideSlide(RexiPose.tangga, 'Ada tiga babak di ceritamu',
      'Sebagai Pathfinder kamu mencari arah. Sebagai Builder kamu membangun portofolio. Sebagai Achiever kamu siap melamar. Misi membawamu ke babak berikutnya.'),
  GuideSlide(RexiPose.ide, 'Sekarang kamu di babak mana?',
      'Ceritakan sedikit lewat 4 pertanyaan singkat. Setelah itu aku tunjukkan langkah pertama kita.'),
];

/// Yang terbuka saat naik ke [to]. Hanya fitur yang sudah bisa dipakai.
({List<GuideSlide> slides, String action, String route})? upgradeGuide(
        PersonaType? to) =>
    switch (to) {
      PersonaType.builder => (
          slides: const [
            GuideSlide(RexiPose.cari, 'Ada pintu baru untukmu',
                'Namanya Uji Kecocokan Profesi. Pilih profesi incaranmu, lalu kita lihat seberapa cocok dengan profilmu.'),
            GuideSlide(RexiPose.tangga, 'Babak ini tentang pengalaman',
                'Catat minimal $portfolioActivitiesForMission kegiatan di Portofolio. Kalau sudah, kita naik ke Achiever.'),
          ],
          action: 'Coba Uji Kecocokan',
          route: '/kenali/fit-check/pick',
        ),
      PersonaType.achiever => (
          slides: const [
            GuideSlide(RexiPose.laptop, 'Pintu terkunci itu terbuka!',
                'Ini CV Generator. AI merangkai Portofolio dan Jejak Studimu jadi draf CV, versi ATS atau Profesional.'),
            GuideSlide(RexiPose.dokumen, 'Menemukan lowongan menarik?',
                'Tempel teks lowongannya. Kita cek kecocokannya, lalu buat CV yang disesuaikan.'),
            GuideSlide(RexiPose.bintang, 'Satu hal sebelum melamar',
                'Lihat skor kualitas CV-mu dan bagian yang masih perlu diperbaiki.'),
          ],
          action: 'Buka CV Generator',
          route: '/cv',
        ),
      _ => null,
    };
