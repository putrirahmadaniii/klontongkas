import 'dart:convert';

import 'package:excel/excel.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../database/db_helper.dart';
import '../models/app_transaction.dart';
import 'format.dart';

/// Format file laporan yang bisa diunduh.
enum FormatLaporan {
  pdf('PDF', 'pdf', 'application/pdf'),
  excel(
    'Excel',
    'xlsx',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  ),
  csv('CSV', 'csv', 'text/csv');

  final String label;
  final String ekstensi;
  final String mimeType;

  const FormatLaporan(this.label, this.ekstensi, this.mimeType);
}

/// Menyusun laporan penjualan (PDF, Excel, atau CSV) lalu meminta pengguna
/// menyimpan file lewat dialog "Simpan file" bawaan Android (folder
/// Download, Google Drive, dsb.). Tidak butuh izin penyimpanan.
class ReportExporter {
  ReportExporter._();

  static const MethodChannel _channel =
      MethodChannel('id.klontong.klontongkas/report');

  static final DateFormat _fmtTanggal = DateFormat('dd/MM/yyyy');
  static final DateFormat _fmtJam = DateFormat('HH:mm');
  static final NumberFormat _fmtAngka = NumberFormat.decimalPattern('id_ID');

  /// Membuat laporan untuk rentang [from, to) lalu membuka dialog simpan.
  ///
  /// Mengembalikan nama file bila berhasil disimpan, atau `null` bila
  /// pengguna membatalkan dialog.
  static Future<String?> simpan({
    required DateTime from,
    required DateTime to,
    required String periodeLabel,
    required FormatLaporan format,
  }) async {
    final db = DbHelper.instance;
    final summary = await db.getSummary(from, to);
    final top = await db.getTopProducts(from, to, limit: 1000);
    final trxs = await db.getTransactionsBetween(from, to);
    final now = DateTime.now();

    final Uint8List bytes;
    switch (format) {
      case FormatLaporan.pdf:
        bytes = await buildPdf(
          summary: summary,
          top: top,
          trxs: trxs,
          periodeLabel: periodeLabel,
          dicetak: now,
        );
      case FormatLaporan.excel:
        bytes = buildExcel(
          summary: summary,
          top: top,
          trxs: trxs,
          periodeLabel: periodeLabel,
          dicetak: now,
        );
      case FormatLaporan.csv:
        bytes = Uint8List.fromList(
          utf8.encode(
            buildCsv(
              summary: summary,
              top: top,
              trxs: trxs,
              periodeLabel: periodeLabel,
              dicetak: now,
            ),
          ),
        );
    }

    final fileName =
        'Laporan_KlontongKas_${DateFormat('yyyyMMdd_HHmm').format(now)}'
        '.${format.ekstensi}';

    final hasil = await _channel.invokeMapMethod<String, dynamic>('saveFile', {
      'fileName': fileName,
      'mimeType': format.mimeType,
      'bytes': bytes,
    });
    if (hasil == null) return null;
    return (hasil['fileName'] as String?) ?? fileName;
  }

  static String _esc(Object? value) {
    final text = value?.toString() ?? '';
    if (text.contains(';') ||
        text.contains('"') ||
        text.contains('\n') ||
        text.contains('\r')) {
      return '"${text.replaceAll('"', '""')}"';
    }
    return text;
  }

  static String _row(List<Object?> cells) => cells.map(_esc).join(';');

  /// Isi file CSV. Dipisah titik koma agar langsung rapi di Excel berbahasa
  /// Indonesia, dan diberi BOM UTF-8 supaya huruf/simbol tidak rusak.
  static String buildCsv({
    required ReportSummary summary,
    required List<TopProduct> top,
    required List<AppTransaction> trxs,
    required String periodeLabel,
    required DateTime dicetak,
  }) {
    final b = StringBuffer('\uFEFF');

    b.writeln(_row(['Laporan Penjualan KlontongKas']));
    b.writeln(_row(['Periode', periodeLabel]));
    b.writeln(
      _row([
        'Dicetak',
        '${tanggalLengkap(dicetak)} ${_fmtJam.format(dicetak)}',
      ]),
    );
    b.writeln();

    b.writeln(_row(['Ringkasan']));
    b.writeln(_row(['Keterangan', 'Nilai']));
    b.writeln(_row(['Omzet (Rp)', summary.omzet]));
    b.writeln(_row(['Laba Kotor (Rp)', summary.laba]));
    b.writeln(_row(['Jumlah Transaksi', summary.jumlahTransaksi]));
    b.writeln();

    b.writeln(_row(['Produk Terlaris']));
    b.writeln(
      _row(['No', 'Nama Produk', 'Jumlah Terjual', 'Pendapatan (Rp)']),
    );
    if (top.isEmpty) {
      b.writeln(_row(['-', 'Belum ada penjualan pada periode ini', 0, 0]));
    } else {
      for (var i = 0; i < top.length; i++) {
        final p = top[i];
        b.writeln(_row([i + 1, p.nama, p.qty, p.pendapatan]));
      }
    }
    b.writeln();

    b.writeln(_row(['Daftar Transaksi']));
    b.writeln(
      _row([
        'No',
        'Tanggal',
        'Jam',
        'Total (Rp)',
        'Bayar (Rp)',
        'Kembalian (Rp)',
      ]),
    );
    if (trxs.isEmpty) {
      b.writeln(_row(['-', '-', '-', 0, 0, 0]));
    } else {
      for (var i = 0; i < trxs.length; i++) {
        final t = trxs[i];
        b.writeln(
          _row([
            i + 1,
            _fmtTanggal.format(t.tanggal),
            _fmtJam.format(t.tanggal),
            t.total,
            t.bayar,
            t.kembalian,
          ]),
        );
      }
    }

    return b.toString();
  }

  // ------------------------------------------------------------------ Excel

  /// Isi file Excel (.xlsx) dengan satu sheet "Laporan" berisi ringkasan,
  /// produk terlaris, dan daftar transaksi. Angka rupiah ditulis sebagai
  /// angka (bukan teks) supaya bisa dihitung ulang di Excel.
  static Uint8List buildExcel({
    required ReportSummary summary,
    required List<TopProduct> top,
    required List<AppTransaction> trxs,
    required String periodeLabel,
    required DateTime dicetak,
  }) {
    final excel = Excel.createExcel();
    const namaSheet = 'Laporan';
    final bawaan = excel.getDefaultSheet();
    var sheetAwal = bawaan;
    if (sheetAwal == null && excel.tables.isNotEmpty) {
      sheetAwal = excel.tables.keys.first;
    }
    if (sheetAwal != null && sheetAwal != namaSheet) {
      excel.rename(sheetAwal, namaSheet);
    }
    final sheet = excel[namaSheet];

    const kolomTerakhir = 5; // A..F

    final warnaHijau = ExcelColor.fromHexString('FF2E7D32');
    final warnaHijauMuda = ExcelColor.fromHexString('FFE8F5E9');
    final warnaHijauTua = ExcelColor.fromHexString('FF1B5E20');
    final warnaGaris = ExcelColor.fromHexString('FFBDBDBD');
    final warnaZebra = ExcelColor.fromHexString('FFF7F7F7');
    final warnaAbu = ExcelColor.fromHexString('FF616161');

    final garisTipis = Border(
      borderStyle: BorderStyle.Thin,
      borderColorHex: warnaGaris,
    );

    CellStyle gaya({
      bool tebal = false,
      int ukuran = 11,
      ExcelColor warnaTeks = ExcelColor.black,
      ExcelColor? latar,
      HorizontalAlign rata = HorizontalAlign.Left,
      bool garis = false,
      NumFormat? formatAngka,
    }) {
      return CellStyle(
        bold: tebal,
        fontSize: ukuran,
        fontColorHex: warnaTeks,
        backgroundColorHex: latar ?? ExcelColor.none,
        horizontalAlign: rata,
        verticalAlign: VerticalAlign.Center,
        textWrapping: TextWrapping.WrapText,
        leftBorder: garis ? garisTipis : null,
        rightBorder: garis ? garisTipis : null,
        topBorder: garis ? garisTipis : null,
        bottomBorder: garis ? garisTipis : null,
        numberFormat: formatAngka ?? NumFormat.standard_0,
      );
    }

    final gayaJudul = gaya(
      tebal: true,
      ukuran: 16,
      warnaTeks: ExcelColor.white,
      latar: warnaHijau,
      rata: HorizontalAlign.Center,
    );
    final gayaSeksi = gaya(
      tebal: true,
      ukuran: 12,
      warnaTeks: warnaHijauTua,
      latar: warnaHijauMuda,
    );
    final gayaInfoLabel = gaya(tebal: true, warnaTeks: warnaAbu);
    final gayaInfo = gaya();

    CellStyle gayaKepala({HorizontalAlign rata = HorizontalAlign.Left}) => gaya(
          tebal: true,
          warnaTeks: ExcelColor.white,
          latar: warnaHijau,
          rata: rata,
          garis: true,
        );

    CellStyle gayaSel({
      HorizontalAlign rata = HorizontalAlign.Left,
      bool angka = false,
      bool zebra = false,
    }) =>
        gaya(
          rata: rata,
          garis: true,
          latar: zebra ? warnaZebra : null,
          formatAngka: angka ? NumFormat.standard_3 : null,
        );

    void isi(int baris, int kolom, CellValue nilai, CellStyle gayaSel) {
      final sel = sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: kolom, rowIndex: baris),
      );
      sel.value = nilai;
      sel.cellStyle = gayaSel;
    }

    void gabung(int baris, int kolomAwal, int kolomAkhir, CellStyle gayaSel) {
      if (kolomAkhir <= kolomAwal) return;
      final awal =
          CellIndex.indexByColumnRow(columnIndex: kolomAwal, rowIndex: baris);
      final akhir =
          CellIndex.indexByColumnRow(columnIndex: kolomAkhir, rowIndex: baris);
      sheet.merge(awal, akhir);
      sheet.setMergedCellStyle(awal, gayaSel);
    }

    void tulisGabung(
      int baris,
      int kolomAwal,
      int kolomAkhir,
      CellValue nilai,
      CellStyle gayaSel,
    ) {
      isi(baris, kolomAwal, nilai, gayaSel);
      gabung(baris, kolomAwal, kolomAkhir, gayaSel);
    }

    // Judul & info periode.
    tulisGabung(
      0,
      0,
      kolomTerakhir,
      TextCellValue('Laporan Penjualan KlontongKas'),
      gayaJudul,
    );
    tulisGabung(1, 0, 0, TextCellValue('Periode'), gayaInfoLabel);
    tulisGabung(1, 1, kolomTerakhir, TextCellValue(periodeLabel), gayaInfo);
    tulisGabung(2, 0, 0, TextCellValue('Dicetak'), gayaInfoLabel);
    tulisGabung(
      2,
      1,
      kolomTerakhir,
      TextCellValue('${tanggalLengkap(dicetak)} ${_fmtJam.format(dicetak)}'),
      gayaInfo,
    );

    // Ringkasan.
    var baris = 4;
    tulisGabung(
      baris,
      0,
      kolomTerakhir,
      TextCellValue('Ringkasan'),
      gayaSeksi,
    );
    baris++;
    tulisGabung(
      baris,
      0,
      2,
      TextCellValue('Keterangan'),
      gayaKepala(),
    );
    isi(
      baris,
      3,
      TextCellValue('Nilai'),
      gayaKepala(rata: HorizontalAlign.Right),
    );
    baris++;
    final ringkasan = <(String, int)>[
      ('Omzet (Rp)', summary.omzet),
      ('Laba Kotor (Rp)', summary.laba),
      ('Jumlah Transaksi', summary.jumlahTransaksi),
    ];
    for (final (label, nilai) in ringkasan) {
      tulisGabung(
        baris,
        0,
        2,
        TextCellValue(label),
        gayaSel(),
      );
      isi(
        baris,
        3,
        IntCellValue(nilai),
        gayaSel(rata: HorizontalAlign.Right, angka: true),
      );
      baris++;
    }

    // Produk terlaris.
    baris += 1;
    tulisGabung(
      baris,
      0,
      kolomTerakhir,
      TextCellValue('Produk Terlaris'),
      gayaSeksi,
    );
    baris++;
    final kepalaProduk = <(String, HorizontalAlign)>[
      ('No', HorizontalAlign.Center),
      ('Nama Produk', HorizontalAlign.Left),
      ('Jumlah Terjual', HorizontalAlign.Right),
      ('Pendapatan (Rp)', HorizontalAlign.Right),
    ];
    for (var i = 0; i < kepalaProduk.length; i++) {
      final (teks, rata) = kepalaProduk[i];
      isi(baris, i, TextCellValue(teks), gayaKepala(rata: rata));
    }
    baris++;
    if (top.isEmpty) {
      isi(baris, 0, TextCellValue('-'), gayaSel(rata: HorizontalAlign.Center));
      isi(
        baris,
        1,
        TextCellValue('Belum ada penjualan pada periode ini'),
        gayaSel(),
      );
      isi(baris, 2, TextCellValue(''), gayaSel(rata: HorizontalAlign.Right));
      isi(
        baris,
        3,
        IntCellValue(0),
        gayaSel(rata: HorizontalAlign.Right, angka: true),
      );
      baris++;
    } else {
      for (var i = 0; i < top.length; i++) {
        final p = top[i];
        final zebra = i.isOdd;
        isi(
          baris,
          0,
          IntCellValue(i + 1),
          gayaSel(rata: HorizontalAlign.Center, zebra: zebra),
        );
        isi(baris, 1, TextCellValue(p.nama), gayaSel(zebra: zebra));
        isi(
          baris,
          2,
          IntCellValue(p.qty),
          gayaSel(rata: HorizontalAlign.Right, angka: true, zebra: zebra),
        );
        isi(
          baris,
          3,
          IntCellValue(p.pendapatan),
          gayaSel(rata: HorizontalAlign.Right, angka: true, zebra: zebra),
        );
        baris++;
      }
    }

    // Daftar transaksi.
    baris += 1;
    tulisGabung(
      baris,
      0,
      kolomTerakhir,
      TextCellValue('Daftar Transaksi'),
      gayaSeksi,
    );
    baris++;
    final kepalaTransaksi = <(String, HorizontalAlign)>[
      ('No', HorizontalAlign.Center),
      ('Tanggal', HorizontalAlign.Left),
      ('Jam', HorizontalAlign.Center),
      ('Total (Rp)', HorizontalAlign.Right),
      ('Bayar (Rp)', HorizontalAlign.Right),
      ('Kembalian (Rp)', HorizontalAlign.Right),
    ];
    for (var i = 0; i < kepalaTransaksi.length; i++) {
      final (teks, rata) = kepalaTransaksi[i];
      isi(baris, i, TextCellValue(teks), gayaKepala(rata: rata));
    }
    baris++;
    if (trxs.isEmpty) {
      isi(baris, 0, TextCellValue('-'), gayaSel(rata: HorizontalAlign.Center));
      isi(
        baris,
        1,
        TextCellValue('Belum ada transaksi pada periode ini'),
        gayaSel(),
      );
      for (var i = 2; i <= 5; i++) {
        isi(baris, i, TextCellValue(''), gayaSel());
      }
      baris++;
    } else {
      for (var i = 0; i < trxs.length; i++) {
        final t = trxs[i];
        final zebra = i.isOdd;
        isi(
          baris,
          0,
          IntCellValue(i + 1),
          gayaSel(rata: HorizontalAlign.Center, zebra: zebra),
        );
        isi(
          baris,
          1,
          TextCellValue(_fmtTanggal.format(t.tanggal)),
          gayaSel(zebra: zebra),
        );
        isi(
          baris,
          2,
          TextCellValue(_fmtJam.format(t.tanggal)),
          gayaSel(rata: HorizontalAlign.Center, zebra: zebra),
        );
        isi(
          baris,
          3,
          IntCellValue(t.total),
          gayaSel(rata: HorizontalAlign.Right, angka: true, zebra: zebra),
        );
        isi(
          baris,
          4,
          IntCellValue(t.bayar),
          gayaSel(rata: HorizontalAlign.Right, angka: true, zebra: zebra),
        );
        isi(
          baris,
          5,
          IntCellValue(t.kembalian),
          gayaSel(rata: HorizontalAlign.Right, angka: true, zebra: zebra),
        );
        baris++;
      }
    }

    sheet.setColumnWidth(0, 7);
    sheet.setColumnWidth(1, 36);
    sheet.setColumnWidth(2, 16);
    sheet.setColumnWidth(3, 18);
    sheet.setColumnWidth(4, 16);
    sheet.setColumnWidth(5, 18);

    final hasil = excel.save();
    if (hasil == null) {
      throw StateError('Gagal menyusun file Excel.');
    }
    return Uint8List.fromList(hasil);
  }

  // -------------------------------------------------------------------- PDF

  /// Membuat file PDF A4 berisi ringkasan, produk terlaris, dan daftar
  /// transaksi. Tabel panjang otomatis berlanjut ke halaman berikutnya.
  static Future<Uint8List> buildPdf({
    required ReportSummary summary,
    required List<TopProduct> top,
    required List<AppTransaction> trxs,
    required String periodeLabel,
    required DateTime dicetak,
  }) async {
    final doc = pw.Document(
      title: 'Laporan Penjualan KlontongKas',
      author: 'KlontongKas',
      creator: 'KlontongKas',
    );

    const hijau = PdfColor.fromInt(0xFF2E7D32);
    const hijauMuda = PdfColor.fromInt(0xFFE8F5E9);
    const hijauTua = PdfColor.fromInt(0xFF1B5E20);
    const abu = PdfColor.fromInt(0xFF616161);
    const garis = PdfColor.fromInt(0xFFBDBDBD);
    const zebra = PdfColor.fromInt(0xFFF7F7F7);

    // Pakai angka biasa (bukan simbol khusus) supaya aman dengan font
    // bawaan PDF (Helvetica).
    String rp(num nilai) => 'Rp ${_fmtAngka.format(nilai)}';

    final gayaJudulTabel = pw.TextStyle(
      fontSize: 12.5,
      fontWeight: pw.FontWeight.bold,
      color: hijauTua,
    );
    final gayaIsi = pw.TextStyle(fontSize: 8.5);
    final gayaKepala = pw.TextStyle(
      fontSize: 8.5,
      fontWeight: pw.FontWeight.bold,
      color: PdfColors.white,
    );
    final batasTabel = pw.TableBorder.all(color: garis, width: 0.5);
    const paddingSel = pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4);

    pw.Widget kotakRingkasan(String label, String nilai) => pw.Expanded(
          child: pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: pw.BoxDecoration(
              color: hijauMuda,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: hijau.withAlpha(0.35), width: 0.6),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(label, style: pw.TextStyle(fontSize: 8.5, color: abu)),
                pw.SizedBox(height: 3),
                pw.Text(
                  nilai,
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                    color: hijauTua,
                  ),
                ),
              ],
            ),
          ),
        );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(30, 30, 30, 34),
        maxPages: 200,
        footer: (ctx) => pw.Container(
          margin: const pw.EdgeInsets.only(top: 10),
          padding: const pw.EdgeInsets.only(top: 6),
          decoration: const pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: garis, width: 0.6)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'KlontongKas - Laporan Penjualan',
                style: pw.TextStyle(fontSize: 8, color: abu),
              ),
              pw.Text(
                'Halaman ${ctx.pageNumber} dari ${ctx.pagesCount}',
                style: pw.TextStyle(fontSize: 8, color: abu),
              ),
            ],
          ),
        ),
        build: (ctx) => [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Laporan Penjualan',
                      style: pw.TextStyle(
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                        color: hijau,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'KlontongKas',
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                        color: abu,
                      ),
                    ),
                  ],
                ),
              ),
              pw.Text(
                'Dicetak: ${tanggalLengkap(dicetak)} ${_fmtJam.format(dicetak)}',
                style: pw.TextStyle(fontSize: 8.5, color: abu),
              ),
            ],
          ),
          pw.SizedBox(height: 6),
          pw.Container(height: 2, color: hijau),
          pw.SizedBox(height: 8),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'Periode: ',
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Expanded(
                child: pw.Text(
                  periodeLabel,
                  style: const pw.TextStyle(fontSize: 10),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Row(
            children: [
              kotakRingkasan('Omzet', rp(summary.omzet)),
              pw.SizedBox(width: 8),
              kotakRingkasan('Laba Kotor', rp(summary.laba)),
              pw.SizedBox(width: 8),
              kotakRingkasan('Jumlah Transaksi', '${summary.jumlahTransaksi}'),
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Text('Produk Terlaris', style: gayaJudulTabel),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: const [
              'No',
              'Nama Produk',
              'Jumlah Terjual',
              'Pendapatan (Rp)',
            ],
            data: top.isEmpty
                ? [
                    ['-', 'Belum ada penjualan pada periode ini', '0', '0'],
                  ]
                : [
                    for (var i = 0; i < top.length; i++)
                      [
                        '${i + 1}',
                        top[i].nama,
                        '${top[i].qty}',
                        rp(top[i].pendapatan),
                      ],
                  ],
            headerStyle: gayaKepala,
            headerDecoration: const pw.BoxDecoration(color: hijau),
            headerAlignments: const {
              0: pw.Alignment.center,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerRight,
              3: pw.Alignment.centerRight,
            },
            cellStyle: gayaIsi,
            cellAlignments: const {
              0: pw.Alignment.center,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerRight,
              3: pw.Alignment.centerRight,
            },
            columnWidths: const {
              0: pw.FixedColumnWidth(30),
              1: pw.FlexColumnWidth(4),
              2: pw.FixedColumnWidth(70),
              3: pw.FixedColumnWidth(88),
            },
            border: batasTabel,
            headerPadding: paddingSel,
            cellPadding: paddingSel,
            oddRowDecoration: const pw.BoxDecoration(color: zebra),
          ),
          pw.SizedBox(height: 16),
          pw.Text('Daftar Transaksi', style: gayaJudulTabel),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: const [
              'No',
              'Tanggal',
              'Jam',
              'Total (Rp)',
              'Bayar (Rp)',
              'Kembalian (Rp)',
            ],
            data: trxs.isEmpty
                ? [
                    [
                      '-',
                      'Belum ada transaksi pada periode ini',
                      '',
                      '',
                      '',
                      '',
                    ],
                  ]
                : [
                    for (var i = 0; i < trxs.length; i++)
                      [
                        '${i + 1}',
                        _fmtTanggal.format(trxs[i].tanggal),
                        _fmtJam.format(trxs[i].tanggal),
                        rp(trxs[i].total),
                        rp(trxs[i].bayar),
                        rp(trxs[i].kembalian),
                      ],
                  ],
            headerStyle: gayaKepala,
            headerDecoration: const pw.BoxDecoration(color: hijau),
            headerAlignments: const {
              0: pw.Alignment.center,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.center,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerRight,
              5: pw.Alignment.centerRight,
            },
            cellStyle: gayaIsi,
            cellAlignments: const {
              0: pw.Alignment.center,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.center,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerRight,
              5: pw.Alignment.centerRight,
            },
            columnWidths: const {
              0: pw.FixedColumnWidth(28),
              1: pw.FixedColumnWidth(62),
              2: pw.FixedColumnWidth(40),
              3: pw.FlexColumnWidth(1),
              4: pw.FlexColumnWidth(1),
              5: pw.FlexColumnWidth(1),
            },
            border: batasTabel,
            headerPadding: paddingSel,
            cellPadding: paddingSel,
            oddRowDecoration: const pw.BoxDecoration(color: zebra),
          ),
        ],
      ),
    );

    return doc.save();
  }
}
