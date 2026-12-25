# KlontongKas

Aplikasi kasir dan pengelola stok untuk **warung klontong**, dibuat dengan Flutter sebagai proyek UAS Pemrograman Mobile. Semua data disimpan lokal di perangkat (SQLite), tanpa login dan tanpa koneksi internet.

## Fitur

- **Beranda**: omzet, laba, dan jumlah transaksi hari ini, plus daftar stok menipis.
- **Kasir**: kamera scan barcode terbuka otomatis dan besar di bagian atas layar, jadi pengguna tinggal mengarahkan kamera ke produk. Setelah barcode terbaca, muncul konfirmasi nama barang, harga, dan stok sebelum barang masuk keranjang (mencegah salah scan). Di bawah stok ada pilihan **+ jumlah pembelian** (tombol kurang / tambah besar, maksimal sesuai sisa stok, subtotal langsung terlihat), jadi pembeli bisa mengambil beberapa barang sekaligus. Barang yang dikonfirmasi langsung masuk keranjang (scan berulang untuk menambah jumlah; barcode yang sama tidak dihitung dobel selama masih terlihat di kamera). Ada tombol senter dan ganti kamera. Bisa juga cari barang, ganti kategori dengan mengetuk kartu kategori di atas **atau menggeser daftar produk ke kiri/kanan** (geser ke kiri = kategori berikutnya, ke kanan = kategori sebelumnya, berputar sampai "Semua"; kartu kategori yang aktif otomatis terlihat), dan ketuk barang untuk menambah ke keranjang (jumlah barang tampil di samping tombol + dengan ukuran kotak yang sama), atur jumlah, hitung total, uang dibayar (ada tombol uang pas dan nominal cepat), kembalian. Di lembar **Keranjang** (tampilan bayar), setiap barang punya **kotak ceklis** yang semuanya aktif secara bawaan: hilangkan ceklis barang yang tidak jadi dibeli agar tampil redup bertanda "Tidak dihitung" dan tidak ikut dihitung dalam total, jumlah barang, uang kurang/kembalian, maupun transaksi yang tersimpan; ada tombol **Ceklis semua**, dan kalau belum ada barang yang diceklis tombol **Bayar & Simpan** dinonaktifkan dengan peringatan. Bagian **Uang Masuk (Dibayar)** diberi warna hijau dan huruf besar, sedangkan **Uang Keluar (Kembalian)** diberi warna oranye, dan popup **Transaksi Berhasil** menampilkan keduanya dengan warna yang sama supaya mudah dibedakan. Jumlah barang dan total belanja ditampilkan besar. Stok berkurang otomatis dan tidak bisa melebihi stok yang ada. Barcode yang belum terdaftar atau stok habis ditolak dengan pesan jelas.
- **Kategori berbentuk kartu**: deretan kartu berikon untuk tiap kategori (Semua, Sembako, Minuman, Makanan Ringan, Mie & Makanan Instan, Rokok, Kebutuhan Rumah, Lainnya) di layar Kasir dan Produk & Stok. Ketuk kartu untuk memfilter, ketuk lagi untuk menampilkan semua. Di layar Kasir, kategori juga bisa diganti dengan menggeser daftar produk ke kiri/kanan; kartu kategori yang aktif otomatis digulir ke tengah.
- **Produk & Stok**: tambah, ubah (ketuk produk), hapus (lewat menu titik tiga pada produk), cari, dan filter per kategori. Di form Tambah Produk kamera scan terbuka otomatis besar di bagian atas (di form Ubah Produk tekan "Mulai Scan"), setiap barcode yang terbaca ditampilkan dalam konfirmasi sebelum mengisi kolom barcode; barcode juga bisa diketik manual dan tidak boleh dipakai dua produk. Stok di bawah batas minimum ditandai merah.
- **Import produk dari Excel**: tombol **Import dari Excel** di layar Produk & Stok membuka file picker Android untuk memilih file `.xlsx`. Kolom wajib: Nama Produk, Harga Beli, Harga Jual, Stok; kolom opsional: Kategori, Satuan, Stok Minimum, Barcode. Semua baris divalidasi lebih dulu (angka, kategori, barcode unik); kalau ada kesalahan, import dibatalkan dan letak kesalahannya ditampilkan per baris. Tombol **Template** mengunduh contoh file Excel lengkap dengan petunjuk pengisian.
- **Riwayat**: daftar transaksi per tanggal beserta detail barang yang dibeli. Setiap transaksi menampilkan badge hijau **Uang masuk** (dibayar) dan badge oranye **Kembalian**; di detail transaksi nominal **Uang Masuk (Dibayar)** berwarna hijau dan **Uang Keluar (Kembalian)** berwarna oranye dengan huruf besar.
- **Laporan**: omzet, laba kotor, jumlah transaksi, dan 5 produk terlaris untuk periode hari ini, 7 hari, atau 30 hari. Tersedia tiga tombol unduh: **PDF**, **Excel (.xlsx)**, dan **CSV**. Semuanya berisi ringkasan, semua produk terlaris, dan daftar transaksi pada periode terpilih, lalu membuka dialog simpan bawaan Android (default folder Download, tanpa izin tambahan). File PDF siap cetak, file Excel berisi angka asli yang bisa dihitung ulang, dan file CSV memakai pemisah titik koma agar rapi di Excel berbahasa Indonesia.
- **Tampilan ramah orang tua**: teks lebih besar, tombol tinggi (minimal 56 px) dengan ikon jelas, warna kontras, dan kartu produk yang mudah diketuk.
- Mode terang dan gelap mengikuti pengaturan perangkat.
- Data contoh (12 produk) dimasukkan otomatis saat pertama kali dibuka.

## Teknologi

| Bagian | Paket |
| --- | --- |
| Framework | Flutter (Dart 3.9+) |
| Database lokal | `sqflite`, `path` |
| State management | `provider` |
| Format rupiah dan tanggal | `intl` |
| Pemindai barcode | `mobile_scanner` |
| Laporan PDF | `pdf` |
| Laporan & import Excel | `excel` |

## Struktur proyek

```
lib/
  main.dart                  titik masuk, tema, navigasi bawah
  models/                    Product, CartItem, AppTransaction
  database/db_helper.dart    SQLite: skema, data contoh, query, laporan
  providers/                 ProductProvider, CartProvider
  screens/                   home, cashier, product_list, product_form, history, report
  theme/app_theme.dart       tema terang & gelap, ukuran teks dan tombol besar
  widgets/stat_card.dart     kartu statistik
  widgets/product_avatar.dart ikon dan warna per kategori produk
  widgets/category_icon_bar.dart kartu kategori berikon untuk filter
  widgets/swipe_kategori_area.dart geser daftar produk kiri/kanan ganti kategori
  widgets/money_flow_tile.dart kotak uang masuk (hijau) & uang keluar (oranye)
  widgets/barcode_scanner_panel.dart panel kamera scan barcode inline
  utils/format.dart          format rupiah, tanggal, daftar kategori
  utils/report_exporter.dart susun laporan PDF/Excel/CSV & dialog simpan
  utils/product_importer.dart baca file Excel, validasi, & template import
android/app/src/main/kotlin/id/klontong/klontongkas/MainActivity.kt
                             kanal native simpan file laporan & pilih file Excel
```

## Skema database

- `products` (id, nama, kategori, barcode, satuan, harga_beli, harga_jual, stok, stok_minimum) dengan indeks unik pada `barcode`
- `transactions` (id, tanggal, total, bayar, kembalian)
- `transaction_items` (id, transaction_id, product_id, nama_produk, harga_jual, harga_beli, qty)

Nama produk dan harga disalin ke `transaction_items` sehingga riwayat tidak berubah ketika produk diedit atau dihapus.

Database versi 2. Pengguna yang sudah memasang versi 1 otomatis dimigrasi (kolom `barcode` ditambahkan tanpa menghapus data). Saat pengembangan, kalau database lama bermasalah, uninstall aplikasi di emulator lalu jalankan ulang.

## Izin kamera (wajib untuk fitur scan)

Setelah `flutter create`, tambahkan izin berikut.

**Android**: di `android/app/src/main/AndroidManifest.xml`, di dalam `<manifest>` dan di atas `<application>`:

```xml
<uses-permission android:name="android.permission.CAMERA" />
```

Kalau build gagal karena `minSdk`, buka `android/app/build.gradle(.kts)` dan set `minSdk = 23`.

**iOS** (jika dipakai): di `ios/Runner/Info.plist`:

```xml
<key>NSCameraUsageDescription</key>
<string>Kamera dipakai untuk memindai barcode barang.</string>
```

Aplikasi akan meminta izin kamera saat layar Kasir atau form Tambah Produk dibuka pertama kali. Scan hanya berjalan di HP sungguhan, tidak di sebagian besar emulator.

## Cara menjalankan

Pastikan Flutter 3.35 atau lebih baru sudah terpasang (`flutter --version`).

Folder ini hanya berisi kode Dart (`lib/`) dan `pubspec.yaml`. Folder platform (`android/`, `ios/`) dibuat oleh Flutter:

```bash
# 1. Buat kerangka proyek Flutter
flutter create klontongkas
cd klontongkas

# 2. Ganti lib/ dan pubspec.yaml dengan milik repositori ini
#    (hapus lib/ bawaan, salin lib/ dan pubspec.yaml dari repositori)
#    Salin juga MainActivity.kt dari repositori ke
#    android/app/src/main/kotlin/id/klontong/klontongkas/MainActivity.kt
#    supaya unduh laporan (PDF/Excel/CSV) dan import produk dari Excel bisa dipakai.

# 3. Ambil dependensi dan jalankan
flutter pub get
flutter run
```

## Membuat APK release

```bash
flutter build apk --release
```

Hasilnya ada di `build/app/outputs/flutter-apk/app-release.apk`. Coba pasang di HP sungguhan sebelum dikumpulkan.

Catatan: nama aplikasi di launcher bisa diubah lewat `android:label` di `android/app/src/main/AndroidManifest.xml`.

## Tangkapan layar

Tambahkan tangkapan layar di sini (Beranda, Kasir, Produk, Riwayat, Laporan).

## Lisensi

Dibuat untuk keperluan tugas kuliah.
