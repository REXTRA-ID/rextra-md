package id.rextra.student

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity: FlutterActivity() {
    // Back di halaman pertama: aplikasi ke latar belakang, bukan ditutup,
    // supaya saat dibuka lagi langsung di halaman terakhir tanpa splash.
    override fun popSystemNavigator(): Boolean = moveTaskToBack(true)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Saluran yang dipakai server untuk semua notifikasi (id "kabar").
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                "kabar", "Kabar REXTRA", NotificationManager.IMPORTANCE_HIGH)
            channel.description = "Pembayaran, masa paket, dan tenggat kegiatan"
            getSystemService(NotificationManager::class.java)
                .createNotificationChannel(channel)
        }
    }
}
