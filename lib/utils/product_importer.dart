import 'package:excel/excel.dart';
import 'package:flutter/services.dart';

import '../models/product.dart';
import 'format.dart';

/// File Excel yang dipilih pengguna untuk diimpor.
class FileExcel {
  final String nama;
  final Uint8List bytes;

  const FileExcel({required this.nama, required this.bytes});
}

/// Hasil pembacaan file Excel: daftar produk siap simpan, atau daftar
/// kesalahan yang perlu diperbaiki pengguna.
class HasilImport {
  final List<Product> produk;
  final List<String> kesalahan;

  const HasilImport({required this.produk, required this.kesalahan});

  bool get adaKesalahan => kesalahan.isNotEmpty;
}

/// Impor data barang dari file Excel (.xlsx) dan unduh template Excel.
/// Memakai kanal native yang sama dengan simpan laporan (dialog bawaan
/// Android, tanpa izin penyimpanan).
class ProductImporter {
  ProductImporter._();

  static const MethodChannel _channel =
      MethodChannel('id.klontong.klontongkas/report');

  static const String mimeExcel =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

  static const List<String> kolomWajib = [
    'Nama Produk',
    'Harga Beli',
    'Harga Jual',
    'Stok',
  ];

  static const List<String> kolomOpsional = [
    'Kategori',
    'Satuan',
    'Stok Minimum',
    'Barcode',
  ];

  static const Map<String, List<String>> _aliasKolom = {
    'nama': ['nama produk', 'nama barang', 'nama', 'produk', 'barang'],
    'kategori': ['kategori', 'kategori produk', 'jenis', 'jenis produk'],
    'satuan': ['satuan', 'unit'],
    'hargaBeli': [
      'harga beli',
      'harga modal',
      'modal',
      'harga beli modal',
    ],
    'hargaJual': ['harga jual', 'harga', 'harga jual ecer', 'harga ecer'],
    'stok': ['stok', 'stok awal', 'jumlah', 'jumlah stok', 'qty', 'kuantitas'],
    'stokMin': [
      'stok minimum',
      'stok min',
      'stok minimal',
      'batas stok menipis',
      'batas stok',
      'stok menipis',
    ],
    'barcode': ['barcode', 'kode barcode', 'kode barang', 'kode', 'kode produk'],
  };

  /// Membuka dialog pilih file bawaan Android lalu membaca file Excel yang
  /// dipilih. Mengembalikan `null` bila pengguna membatalkan.
  static Future<FileExcel?> pilihFileExcel() async {
    final hasil = await _channel.invokeMapMethod<String, dynamic>('pickFile');
    if (hasil == null) return null;
    final data = hasil['bytes'];
    final Uint8List? bytes = switch (data) {
      Uint8List b => b,
      List<int> b => Uint8List.fromList(b),
      _ => null,
    };
    if (bytes == null) return null;
    return FileExcel(
      nama: (hasil['fileName'] as String?) ?? 'data.xlsx',
      bytes: bytes,
    );
  }

  /// Membuka dialog simpan Android untuk mengunduh template import.
  /// Mengembalikan nama file bila tersimpan, atau `null` bila dibatalkan.
  static Future<String?> simpanTemplate() async {
    const nama = 'Template_Import_Produk_KlontongKas.xlsx';
    final hasil = await _channel.invokeMapMethod<String, dynamic>('saveFile', {
      'fileName': nama,
      'mimeType': mimeExcel,
      'bytes': buildTemplateBytes(),
    });
    if (hasil == null) return null;
    return (hasil['fileName'] as String?) ?? nama;
  }

  // --------------------------------------------------------------- Template

  static CellStyle _gaya({
    bool tebal = false,
    int ukuran = 11,
    ExcelColor warnaTeks = ExcelColor.black,
    ExcelColor? latar,
    bool garis = false,
    bool bungkus = true,
    HorizontalAlign rata = HorizontalAlign.Left,
  }) {
    Border? tepi;
    if (garis) {
      tepi = Border(
        borderStyle: BorderStyle.Thin,
        borderColorHex: ExcelColor.fromHexString('FFBDBDBD'),
      );
    }
    return CellStyle(
      bold: tebal,
      fontSize: ukuran,
      fontColorHex: warnaTeks,
      backgroundColorHex: latar ?? ExcelColor.none,
      horizontalAlign: rata,
      verticalAlign: VerticalAlign.Center,
      textWrapping: bungkus ? TextWrapping.WrapText : null,
      leftBorder: tepi,
      rightBorder: tepi,
      topBorder: tepi,
      bottomBorder: tepi,
    );
  }

  static void _isi(
    Sheet sheet,
    int baris,
    int kolom,
    CellValue nilai,
    CellStyle gaya,
  ) {
    final sel = sheet.cell(
      CellIndex.indexByColumnRow(columnIndex: kolom, rowIndex: baris),
    );
    sel.value = nilai;
    sel.cellStyle = gaya;
  }

  /// Isi file template import (.xlsx): sheet "Produk" berisi judul kolom
  /// dan contoh baris, plus sheet "Petunjuk" berisi cara pengisian.
  static Uint8List buildTemplateBytes() {
    final excel = Excel.createExcel();
    const namaSheet = 'Produk';
    final bawaan = excel.getDefaultSheet();
    var sheetAwal = bawaan;
    if (sheetAwal == null && excel.tables.isNotEmpty) {
      sheetAwal = excel.tables.keys.first;
    }
    if (sheetAwal != null && sheetAwal != namaSheet) {
      excel.rename(sheetAwal, namaSheet);
    }
    final sheet = excel[namaSheet];

    final hijau = ExcelColor.fromHexString('FF2E7D32');
    final hijauTua = ExcelColor.fromHexString('FF1B5E20');
    final putih = ExcelColor.white;

    final gayaJudul = _gaya(
      tebal: true,
      ukuran: 11,
      warnaTeks: putih,
      latar: hijau,
      garis: true,
      rata: HorizontalAlign.Center,
    );

    const kolom = [
      'Nama Produk',
      'Kategori',
      'Satuan',
      'Harga Beli',
      'Harga Jual',
      'Stok',
      'Stok Minimum',
      'Barcode',
    ];
    for (var i = 0; i < kolom.length; i++) {
      _isi(sheet, 0, i, TextCellValue(kolom[i]), gayaJudul);
    }

    final contoh = <List<Object?>>[
      ['Beras Premium 5 kg', 'Sembako', 'karung', 62000, 68000, 12, 3, '8991234567890'],
      ['Teh Botol 450 ml', 'Minuman', 'botol', 4000, 5000, 30, 8, '8991234567891'],
      ['Kerupuk Udang', 'Makanan Ringan', 'bungkus', 8000, 10000, 20, 5, ''],
    ];
    final gayaTeks = _gaya(garis: true);
    final gayaTeksTengah = _gaya(garis: true, rata: HorizontalAlign.Center);
    final gayaAngka = _gaya(garis: true, rata: HorizontalAlign.Right);
    for (var r = 0; r < contoh.length; r++) {
      final baris = contoh[r];
      for (var c = 0; c < baris.length; c++) {
        final nilai = baris[c];
        if (nilai is int) {
          _isi(sheet, r + 1, c, IntCellValue(nilai), gayaAngka);
        } else {
          final teks = nilai?.toString() ?? '';
          final gaya = (c == 2 || c == 5 || c == 6 || c == 7)
              ? gayaTeksTengah
              : gayaTeks;
          _isi(sheet, r + 1, c, TextCellValue(teks), gaya);
        }
      }
    }

    const lebar = [28.0, 22.0, 12.0, 14.0, 14.0, 10.0, 14.0, 20.0];
    for (var i = 0; i < lebar.length; i++) {
      sheet.setColumnWidth(i, lebar[i]);
    }

    // Sheet petunjuk pengisian.
    final petunjuk = excel['Petunjuk'];
    final gayaJudulPetunjuk = _gaya(
      tebal: true,
      ukuran: 14,
      warnaTeks: hijauTua,
      bungkus: false,
    );
    final gayaPetunjuk = _gaya(ukuran: 11, bungkus: false);
    final barisPetunjuk = <String>[
      'Cara import produk dari Excel:',
      '',
      '1. Isi sheet "Produk". Jangan mengubah baris pertama (judul kolom).',
      '2. Kolom wajib: Nama Produk, Harga Beli, Harga Jual, Stok.',
      '3. Kolom opsional: Kategori, Satuan, Stok Minimum, Barcode.',
      '4. Kategori yang tersedia: ${kategoriProduk.join(', ')}.',
      '   Kategori kosong atau tidak dikenal akan disimpan sebagai Lainnya.',
      '5. Satuan kosong dianggap pcs. Stok Minimum kosong dianggap 5.',
      '6. Harga Beli, Harga Jual, Stok, dan Stok Minimum harus bilangan bulat.',
      '7. Barcode boleh dikosongkan, tetapi tidak boleh sama dengan produk lain.',
      '8. Hapus baris contoh bila tidak diperlukan.',
      '9. Simpan file dalam format Excel (.xlsx).',
      '10. Di aplikasi, buka Produk & Stok lalu pilih Import dari Excel.',
    ];
    for (var i = 0; i < barisPetunjuk.length; i++) {
      _isi(
        petunjuk,
        i,
        0,
        TextCellValue(barisPetunjuk[i]),
        i == 0 ? gayaJudulPetunjuk : gayaPetunjuk,
      );
    }
    petunjuk.setColumnWidth(0, 100);

    final hasil = excel.save();
    if (hasil == null) {
      throw StateError('Gagal menyusun template Excel.');
    }
    return Uint8List.fromList(hasil);
  }

  // ----------------------------------------------------------------- Parsing

  static String _normalisasiJudul(String teks) {
    var t = teks.toLowerCase();
    t = t.replaceAll(RegExp(r'\(.*?\)'), ' ');
    t = t.replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
    t = t.replaceAll(RegExp(r'\brp\b'), ' ');
    t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
    return t;
  }

  static String _teksSel(Data? sel) {
    final v = sel?.value;
    if (v == null) return '';
    if (v is TextCellValue) return v.value.toString().trim();
    if (v is IntCellValue) return v.value.toString();
    if (v is DoubleCellValue) {
      final d = v.value;
      if (d == d.truncateToDouble()) return d.toInt().toString();
      return d.toString();
    }
    return v.toString().trim();
  }

  static int? _parseBulat(Data? sel) {
    final v = sel?.value;
    if (v == null) return null;
    if (v is IntCellValue) return v.value;
    if (v is DoubleCellValue) {
      final d = v.value;
      if (d.isNaN || d.isInfinite) return null;
      if (d != d.truncateToDouble()) return null;
      return d.toInt();
    }
    if (v is TextCellValue) {
      var s = v.value
          .toString()
          .trim()
          .toLowerCase()
          .replaceAll('rp', '')
          .replaceAll(' ', '')
          .replaceAll('\u00A0', '');
      if (s.isEmpty) return null;
      var negatif = false;
      if (s.startsWith('-')) {
        negatif = true;
        s = s.substring(1);
      }
      // Titik dianggap pemisah ribuan (mis. 15.000).
      s = s.replaceAll('.', '');
      // Koma dianggap pemisah desimal; pecahan nol dianggap bulat.
      if (s.contains(',')) {
        final bagian = s.split(',');
        if (bagian.length != 2 || bagian[1].replaceAll('0', '').isNotEmpty) {
          return null;
        }
        s = bagian[0];
      }
      if (s.isEmpty || !RegExp(r'^\d+$').hasMatch(s)) return null;
      final n = int.tryParse(s);
      if (n == null) return null;
      return negatif ? -n : n;
    }
    return null;
  }

  static Data? _sel(List<Data?> baris, int? kolom) {
    if (kolom == null || kolom < 0 || kolom >= baris.length) return null;
    return baris[kolom];
  }

  /// Membaca file Excel (.xlsx) menjadi daftar produk. Semua baris divalidasi;
  /// bila ada satu saja kesalahan, tidak ada produk yang dikembalikan supaya
  /// data tidak masuk setengah-setengah.
  ///
  /// [barcodeTerpakai] berisi barcode produk yang sudah ada di database.
  static HasilImport parseExcel(
    Uint8List bytes, {
    Set<String> barcodeTerpakai = const {},
  }) {
    final Excel excel;
    try {
      excel = Excel.decodeBytes(bytes);
    } catch (_) {
      return const HasilImport(
        produk: [],
        kesalahan: [
          'File tidak bisa dibaca. Pastikan file berformat Excel (.xlsx) '
              'dan tidak rusak.',
        ],
      );
    }
    if (excel.tables.isEmpty) {
      return const HasilImport(
        produk: [],
        kesalahan: ['File Excel tidak memiliki sheet data.'],
      );
    }

    final sheet = excel.tables.values.first;
    final rows = sheet.rows;
    if (rows.isEmpty) {
      return const HasilImport(
        produk: [],
        kesalahan: ['File Excel kosong.'],
      );
    }

    // Cari baris judul kolom di 10 baris pertama.
    final aliasKeField = <String, String>{};
    _aliasKolom.forEach((field, aliases) {
      for (final a in aliases) {
        aliasKeField[_normalisasiJudul(a)] = field;
      }
    });

    var barisJudul = -1;
    var kolom = <String, int>{};
    for (var r = 0; r < rows.length && r < 10; r++) {
      final calon = <String, int>{};
      for (var c = 0; c < rows[r].length; c++) {
        final judul = _normalisasiJudul(_teksSel(rows[r][c]));
        if (judul.isEmpty) continue;
        final field = aliasKeField[judul];
        if (field != null && !calon.containsKey(field)) {
          calon[field] = c;
        }
      }
      if (calon.containsKey('nama') &&
          calon.containsKey('hargaBeli') &&
          calon.containsKey('hargaJual') &&
          calon.containsKey('stok')) {
        barisJudul = r;
        kolom = calon;
        break;
      }
    }

    if (barisJudul < 0) {
      return const HasilImport(
        produk: [],
        kesalahan: [
          'Judul kolom tidak ditemukan. Baris pertama file harus berisi '
              'kolom: Nama Produk, Kategori, Satuan, Harga Beli, Harga Jual, '
              'Stok, Stok Minimum, Barcode.',
          'Unduh Template Excel untuk contoh format yang benar.',
        ],
      );
    }

    const batasPesan = 20;
    final kesalahan = <String>[];
    var totalKesalahan = 0;
    void catat(String pesan) {
      totalKesalahan++;
      if (kesalahan.length < batasPesan) kesalahan.add(pesan);
    }

    final produk = <Product>[];
    final barcodeDipakai = <String>{...barcodeTerpakai};
    var jumlahBarisData = 0;

    for (var r = barisJudul + 1; r < rows.length; r++) {
      final baris = rows[r];
      String ambil(String field) => _teksSel(_sel(baris, kolom[field]));
      Data? sel(String field) => _sel(baris, kolom[field]);

      final semuaTeks = [
        for (final f in _aliasKolom.keys) ambil(f),
      ];
      if (semuaTeks.every((t) => t.isEmpty)) continue;
      jumlahBarisData++;
      final nomor = r + 1;
      final awalKesalahan = totalKesalahan;

      final nama = ambil('nama');
      if (nama.isEmpty) {
        catat('Baris $nomor: Nama Produk wajib diisi.');
      }

      final kategoriMentah = ambil('kategori');
      final kategori = kategoriMentah.isEmpty
          ? 'Lainnya'
          : kategoriProduk.firstWhere(
              (k) => k.toLowerCase() == kategoriMentah.toLowerCase(),
              orElse: () => 'Lainnya',
            );

      final satuanMentah = ambil('satuan');
      final satuan = satuanMentah.isEmpty ? 'pcs' : satuanMentah;

      final hargaBeli = _parseBulat(sel('hargaBeli'));
      if (hargaBeli == null || hargaBeli < 0) {
        catat(
          'Baris $nomor: Harga Beli harus berupa angka bulat 0 atau lebih.',
        );
      }

      final hargaJual = _parseBulat(sel('hargaJual'));
      if (hargaJual == null || hargaJual < 0) {
        catat(
          'Baris $nomor: Harga Jual harus berupa angka bulat 0 atau lebih.',
        );
      }

      final stok = _parseBulat(sel('stok'));
      if (stok == null || stok < 0) {
        catat('Baris $nomor: Stok harus berupa angka bulat 0 atau lebih.');
      }

      var stokMinimum = 5;
      final stokMinMentah = ambil('stokMin');
      if (stokMinMentah.isNotEmpty) {
        final n = _parseBulat(sel('stokMin'));
        if (n == null || n < 0) {
          catat(
            'Baris $nomor: Stok Minimum harus berupa angka bulat 0 atau lebih.',
          );
        } else {
          stokMinimum = n;
        }
      }

      final barcode = ambil('barcode');
      if (barcode.isNotEmpty && !barcodeDipakai.add(barcode)) {
        catat(
          'Baris $nomor: Barcode "$barcode" sudah dipakai produk lain '
          'atau baris lain.',
        );
      }

      if (totalKesalahan == awalKesalahan &&
          hargaBeli != null &&
          hargaJual != null &&
          stok != null) {
        produk.add(
          Product(
            nama: nama,
            kategori: kategori,
            barcode: barcode.isEmpty ? null : barcode,
            satuan: satuan,
            hargaBeli: hargaBeli,
            hargaJual: hargaJual,
            stok: stok,
            stokMinimum: stokMinimum,
          ),
        );
      }
    }

    if (totalKesalahan > batasPesan) {
      kesalahan.add(
        '... dan ${totalKesalahan - batasPesan} kesalahan lain.',
      );
    }

    if (totalKesalahan == 0 && jumlahBarisData == 0) {
      return const HasilImport(
        produk: [],
        kesalahan: ['Tidak ada data produk di dalam file Excel.'],
      );
    }

    return HasilImport(
      produk: totalKesalahan == 0 ? produk : const [],
      kesalahan: kesalahan,
    );
  }
}
