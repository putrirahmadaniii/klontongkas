import 'package:intl/intl.dart';

final NumberFormat _rupiah =
    NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);

String rupiah(num value) => _rupiah.format(value);

String tanggalLengkap(DateTime d) =>
    DateFormat('EEEE, d MMMM y', 'id_ID').format(d);

String tanggalJam(DateTime d) =>
    DateFormat('d MMM y, HH:mm', 'id_ID').format(d);

String jam(DateTime d) => DateFormat('HH:mm', 'id_ID').format(d);

const List<String> kategoriProduk = [
  'Sembako',
  'Minuman',
  'Makanan Ringan',
  'Mie & Makanan Instan',
  'Rokok',
  'Kebutuhan Rumah',
  'Lainnya',
];

/// Kategori filter yang dipilih berikutnya setelah [current] (berputar
/// kembali ke "Semua" setelah kategori terakhir). `null` berarti "Semua".
String? kategoriSesudah(String? current) {
  if (current == null) return kategoriProduk.first;
  final i = kategoriProduk.indexOf(current);
  if (i < 0) return kategoriProduk.first;
  return i + 1 < kategoriProduk.length ? kategoriProduk[i + 1] : null;
}

/// Kategori filter yang dipilih sebelumnya sebelum [current] (berputar
/// kembali ke kategori terakhir dari "Semua"). `null` berarti "Semua".
String? kategoriSebelum(String? current) {
  if (current == null) return kategoriProduk.last;
  final i = kategoriProduk.indexOf(current);
  if (i < 0) return kategoriProduk.last;
  return i > 0 ? kategoriProduk[i - 1] : null;
}
