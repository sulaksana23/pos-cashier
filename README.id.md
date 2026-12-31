# POS Cashier

[English](README.md) | Bahasa Indonesia

[![CI](https://github.com/sulaksana23/pos-cashier/actions/workflows/ci.yml/badge.svg)](https://github.com/sulaksana23/pos-cashier/actions/workflows/ci.yml) [![License](https://img.shields.io/badge/License-MIT-16a34a)](LICENSE) ![Flutter](https://img.shields.io/badge/Flutter-Android-02569b?logo=flutter&logoColor=white)

Aplikasi kasir Android untuk server [POS](https://github.com/sulaksana23/pos). Tetap bisa berjualan tanpa koneksi, lalu mengirim penjualan saat server terhubung lagi.

![Empat layar aplikasi: pilih produk, pilih varian, terima pembayaran, dan struk saat offline](docs/screens.png)

Gambar memakai data contoh.

## Menjalankan

```shell
flutter pub get
flutter run
```

Di layar masuk, isi alamat server (misalnya `192.168.1.10:8003`), email, dan password akun kasir. HP dan server harus berada di Wi-Fi yang sama, kecuali server punya alamat `https://`. Server perlu versi yang memiliki `/api/catalog` dan migrasinya sudah dijalankan.

## Tes dan APK

```shell
flutter analyze
flutter test
flutter build apk --release --split-per-abi --target-platform android-arm64
```

APK ada di `build/app/outputs/flutter-apk/`. APK rilis masih ditandatangani dengan kunci debug; buat [kunci sendiri](https://docs.flutter.dev/deployment/android#sign-the-app) sebelum dibagikan atau diunggah ke Play Store.

`test_server/` menguji aplikasi dengan server sungguhan di `127.0.0.1:8013`. Pakai database kosong sekali pakai dengan akun `uji@example.com` / `password123`, satu produk seharga 10.150, pajak 11%, dan pembulatan 500. Tes ini mencatat penjualan, jadi jangan arahkan ke database toko.

## Laptop dengan RAM kecil

- Pakai HP asli lewat kabel USB (`flutter run`), bukan emulator. Emulator memakan 2–4 GB RAM.
- Gradle dibatasi 2 GB di `android/gradle.properties`. Kalau build gagal karena kehabisan memori, naikkan `-Xmx2g` menjadi `-Xmx3g`.
- `./gradlew --stop` di folder `android` mengosongkan RAM setelah build.

## Cara kerja penjualan offline

1. Setiap penjualan disimpan dulu di SQLite HP dengan `client_id` acak, lalu dikirim ke server.
2. Kalau server tidak menjawab, penjualan masuk antrean dan struk memakai nomor sementara `OFF-…`.
3. Antrean dikirim ulang setiap 30 detik selama aplikasi terbuka. `client_id` membuat server mencatatnya satu kali saja.
4. Penjualan yang ditolak server tetap ada di daftar Belum terkirim (lewat Akun) beserta alasannya, untuk dikirim ulang atau dihapus.

Server hanya menerima tanggal penjualan offline sampai 7 hari ke belakang; yang lebih lama dicatat dengan tanggal 7 hari lalu.

## Struktur

- `lib/logic/cart.dart`: hitungan total. Harus sama dengan `src/actions/sales.rs` di server.
- `lib/app_state.dart`: keranjang, antrean, dan sinkronisasi.
- `lib/data/`: API, penyimpanan lokal, dan bentuk data.
- `lib/screens/`, `lib/widgets/`: tampilan.

## Mencoba di browser

```shell
flutter build web --release -t lib/main_web.dart --no-web-resources-cdn
python3 tool/web_preview.py
```

Buka `http://localhost:8006/hp` untuk tampilan seukuran HP. Server POS harus jalan di port 8003. Versi ini hanya untuk mencoba; data offline-nya disimpan di browser.

## Lisensi

[MIT](LICENSE), © 2026 Bali Tech Solution.
