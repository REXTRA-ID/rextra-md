import '../../core/brand/brand_widgets.dart';
import '../cv/domain/cv_models.dart' show cvDraftCost, cvMinActivities;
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
  profesi,
  kecocokan,
  rencana,
  roadmap,
  portofolio,
  kegiatan,
  kalender,
  cv,
  cvBuat,
  cvEdit,
  paket,
  token,
  ringkasan,
  pembayaran,
}

/// Langkah yang hanya selesai dengan mengetuk bagian yang disorot, dan
/// ketukannya sampai ke fiturnya. Hanya untuk membuka sesuatu: jangan dipakai
/// untuk tombol yang membayar, memakai token, atau menyimpan data.
enum GuideTap {
  /// Halamannya tetap, misalnya ganti tab. Rexi lanjut bercerita.
  here,

  /// Membuka halaman lain yang punya panduannya sendiri; langkah terakhir.
  away,
}

/// Halaman pembelian boleh dilewati; yang lain diselesaikan dulu.
const skippableGuides = {
  GuideId.paket,
  GuideId.token,
  GuideId.ringkasan,
  GuideId.pembayaran,
};

/// Satu langkah sorotan. [id] dipakai untuk catatan "sudah dilihat" dan, bila
/// [target] kosong, juga nama bagian yang disorot (`GuideTarget`).
class GuideStep {
  const GuideStep(this.id, this.pose, this.title, this.body,
      {String? target, this.only, this.tap})
      : target = target ?? id;
  final String id;
  final String target;
  final RexiPose pose;
  final String title;
  final String body;

  /// Null: cukup dibaca.
  final GuideTap? tap;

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
        'Tahap persona, paket, dan sisa Token Rextra-mu ada di kartu ini.'),
    GuideStep('beranda.menu', RexiPose.ide, 'Empat pintu favoritku',
        'Kenali Diri, Eksplorasi, Kalender, dan Hadiah. Nanti ketuk saja yang bikin kamu penasaran.'),
    GuideStep('beranda.navigasi', RexiPose.peta, 'Biar kita tidak tersesat',
        'Ke mana pun kita pergi, Portofolio, Cari, Kegiatan, dan Profil selalu ada di bawah sini.'),
    GuideStep('beranda.tab_profil', RexiPose.sapa, 'Kangen ceritaku?',
        'Cari aku di Profil, di Panduan Rexi. Misi, paket, dan tokenmu juga ada di sana.'),
    GuideStep('beranda.tab_cari', RexiPose.cari, 'Yuk, kita berangkat!',
        'Perhentian pertama: Kamus Karier. Di sana kita jelajahi profesi digital.',
        tap: GuideTap.away),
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
        'Buka profesi ini. Di dalam, aku jelaskan isinya satu per satu.',
        tap: GuideTap.away),
  ],
  GuideId.profesi: [
    GuideStep('profesi.profil', RexiPose.sapa, 'Kenalan dulu, yuk',
        'Tab Profil bercerita tentang profesi ini: gambarannya dan tugas sehari-harinya.',
        target: 'profesi.isi'),
    GuideStep('profesi.riasec', RexiPose.potensi, 'Ini kode RIASEC-nya',
        'Hurufnya menunjukkan minat yang sejalan. Nanti kita bandingkan dengan kodemu.'),
    GuideStep('profesi.tab_kualifikasi', RexiPose.ide, 'Apa saja syaratnya?',
        'Ketuk Kualifikasi, kita lihat bareng.',
        tap: GuideTap.here),
    GuideStep('profesi.kualifikasi', RexiPose.daftar, 'Bekal yang dibutuhkan',
        'Keahlian dan program studi yang relevan dikumpulkan di sini. Cocokkan dengan yang sudah kamu punya.',
        target: 'profesi.isi'),
    GuideStep('profesi.tab_prospek', RexiPose.peta, 'Lalu, ke mana arahnya?',
        'Ketuk Prospek untuk melihat masa depannya.',
        tap: GuideTap.here),
    GuideStep('profesi.prospek', RexiPose.tangga, 'Jalan di depanmu',
        'Jalur karier dan wawasan pasar kerjanya dikumpulkan di sini.',
        target: 'profesi.isi'),
    GuideStep('profesi.rencana', RexiPose.menulis, 'Suka dengan profesi ini?',
        'Tombol ini membuka formulir Rencana Karier. Posisi tujuannya sudah terisi.'),
    GuideStep('profesi.kecocokan', RexiPose.cari, 'Cocok tidak denganmu?',
        'Ini bagian yang paling seru. Ketuk Cek Kecocokan, ayo kita cari tahu.',
        tap: GuideTap.away),
  ],
  GuideId.kecocokan: [
    GuideStep('kecocokan.tes', RexiPose.menulis, 'Kompasmu belum ada',
        'Ikuti tesnya dulu, ya. RIASEC gratis.'),
    GuideStep('kecocokan.kode', RexiPose.potensi, 'Dua kode, kita bandingkan',
        'Ada kode RIASEC-mu dan kode profesinya. Makin sama huruf dan urutannya, makin cocok.'),
    GuideStep('kecocokan.hasil', RexiPose.bintang, 'Dan ini hasilnya',
        'Kecocokanmu bisa tinggi, sedang, atau rendah. Alasannya ada di bawahnya.'),
    GuideStep('kecocokan.lanjut', RexiPose.peta, 'Setelah ini ke mana?',
        'Pilih langkah berikutnya di sini. Hasil ini petunjuk saja, keputusannya tetap milikmu.'),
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
    GuideStep('portofolio.cv_buka', RexiPose.laptop, 'Pintunya sudah terbuka',
        'Ceritamu siap dijadikan CV. Ketuk kartu CV Generator ini.',
        target: 'portofolio.cv',
        only: {PersonaType.achiever},
        tap: GuideTap.away),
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
    GuideStep('cv.foto', RexiPose.wajah, 'Rapikan kerahmu dulu',
        'Foto formal ini untuk CV Profesional. CV ATS tidak memakai foto.'),
    GuideStep('cv.riwayat', RexiPose.dokumen, 'Yang lama tidak hilang',
        'CV yang pernah kamu buat ada di sini. Buka lagi, ubah, atau unduh.'),
    GuideStep('cv.buat', RexiPose.laptop, 'Kini giliran ceritamu',
        'Ketuk Buat CV Baru. Belum ada token yang terpakai, kita siapkan bahannya dulu.',
        tap: GuideTap.away),
  ],
  GuideId.cvBuat: [
    GuideStep('cvbuat.syarat', RexiPose.kosong, 'Bahannya belum lengkap',
        'CV butuh pendidikan di Jejak Studi dan minimal $cvMinActivities kegiatan di Portofolio. Lengkapi lewat tautan ini.'),
    GuideStep('cvbuat.posisi', RexiPose.cari, 'Mau melamar jadi apa?',
        'Tulis posisi yang dilamar, sama seperti di lowongannya. Isi CV akan diarahkan ke posisi ini.'),
    GuideStep('cvbuat.domisili', RexiPose.surat, 'Bahasa dan kotamu',
        'Pilih bahasa CV sesuai lowongan, lalu isi kota domisilimu.'),
    GuideStep('cvbuat.skill', RexiPose.bintang, 'Kamu jago apa saja?',
        'Pilih skill yang benar-benar kamu kuasai. AI tidak menambahkan skill sendiri.'),
    GuideStep('cvbuat.bahasa', RexiPose.sapa, 'Bisa bahasa lain?',
        'Tambahkan bahasa yang kamu kuasai beserta tingkatnya.'),
    GuideStep('cvbuat.data', RexiPose.daftar, 'Cek bahan ceritanya',
        'Centang hijau berarti siap. Tanda merah berarti datanya masih perlu kamu lengkapi.'),
    GuideStep('cvbuat.biaya', RexiPose.aman, 'Terakhir, soal token',
        'Satu draf memakai $cvDraftCost token, dan hanya terpotong kalau drafnya berhasil dibuat.'),
  ],
  GuideId.cvEdit: [
    GuideStep('cvedit.kualitas', RexiPose.bintang, 'Drafmu sudah jadi!',
        'Cek kualitasnya di sini untuk tahu bagian yang perlu diperbaiki. Gratis untuk draf ini.'),
    GuideStep('cvedit.lowongan', RexiPose.cari, 'Sudah punya lowongan?',
        'Tempel teksnya, lalu lihat syarat mana yang sudah terlihat di CV-mu.'),
    GuideStep('cvedit.ringkasan', RexiPose.menulis, 'Ini kalimat pembukamu',
        'Baca lagi dan ubah sampai terdengar seperti kamu.'),
    GuideStep('cvedit.kegiatan', RexiPose.dokumen, 'Pilih cerita terbaikmu',
        'Setiap kegiatan bisa dimasukkan, dikeluarkan, atau diubah poinnya. Pastikan semuanya benar.'),
    GuideStep('cvedit.unduh', RexiPose.terverifikasi, 'Siap dikirim',
        'Simpan perubahanmu, lalu unduh sebagai CV ATS atau Profesional. Mengunduh ulang gratis.'),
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
