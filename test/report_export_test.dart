import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:klontongkas/models/app_transaction.dart';
import 'package:klontongkas/utils/product_importer.dart';
import 'package:klontongkas/utils/report_exporter.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  const summary = ReportSummary(jumlahTransaksi: 2, omzet: 42000, laba: 8000);
  const top = [
    TopProduct(nama: 'Indomie Goreng', qty: 10, pendapatan: 35000),
    TopProduct(nama: 'Teh Botol', qty: 1, pendapatan: 5000),
  ];
  final trxs = [
    AppTransaction(
      id: 1,
      tanggal: DateTime(2026, 12, 20, 10, 5),
      total: 35000,
      bayar: 50000,
      kembalian: 15000,
    ),
    AppTransaction(
      id: 2,
      tanggal: DateTime(2026, 12, 20, 11, 30),
      total: 7000,
      bayar: 10000,
      kembalian: 3000,
    ),
  ];
  const periode = 'Hari ini, Minggu, 20 Desember 2026';
  final dicetak = DateTime(2026, 12, 20, 12, 30);

  test('buildExcel menghasilkan file xlsx dengan sheet Laporan', () {
    final bytes = ReportExporter.buildExcel(
      summary: summary,
      top: top,
      trxs: trxs,
      periodeLabel: periode,
      dicetak: dicetak,
    );
    expect(bytes.length, greaterThan(1000));
    expect(bytes[0], 0x50); // P
    expect(bytes[1], 0x4B); // K

    final excel = Excel.decodeBytes(bytes);
    expect(excel.tables.keys, contains('Laporan'));
    final rows = excel.tables['Laporan']!.rows;
    expect(
      (rows[0][0]?.value as TextCellValue?)?.value.toString(),
      'Laporan Penjualan KlontongKas',
    );
    expect((rows[6][3]?.value as IntCellValue?)?.value, 42000);
    expect((rows[7][3]?.value as IntCellValue?)?.value, 8000);
    expect((rows[8][3]?.value as IntCellValue?)?.value, 2);
    expect(
      (rows[12][1]?.value as TextCellValue?)?.value.toString(),
      'Indomie Goreng',
    );
    expect(
      (rows[16][3]?.value as TextCellValue?)?.value.toString(),
      'Total (Rp)',
    );
    expect((rows[17][3]?.value as IntCellValue?)?.value, 35000);
    expect((rows[17][5]?.value as IntCellValue?)?.value, 15000);
  });

  test('buildPdf menghasilkan dokumen PDF', () async {
    final bytes = await ReportExporter.buildPdf(
      summary: summary,
      top: top,
      trxs: trxs,
      periodeLabel: periode,
      dicetak: dicetak,
    );
    expect(bytes.length, greaterThan(1000));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });

  test('laporan periode kosong tetap bisa dibuat', () async {
    const kosong = ReportSummary(jumlahTransaksi: 0, omzet: 0, laba: 0);
    final pdf = await ReportExporter.buildPdf(
      summary: kosong,
      top: const [],
      trxs: const [],
      periodeLabel: 'Hari ini, Minggu, 20 Desember 2026',
      dicetak: dicetak,
    );
    expect(String.fromCharCodes(pdf.take(5)), '%PDF-');

    final xlsx = ReportExporter.buildExcel(
      summary: kosong,
      top: const [],
      trxs: const [],
      periodeLabel: 'Hari ini, Minggu, 20 Desember 2026',
      dicetak: dicetak,
    );
    expect(Excel.decodeBytes(xlsx).tables.containsKey('Laporan'), isTrue);
  });

  Uint8List buatXlsx(List<List<Object?>> baris) {
    final excel = Excel.createExcel();
    final sheet = excel[excel.getDefaultSheet()!];
    for (var r = 0; r < baris.length; r++) {
      for (var c = 0; c < baris[r].length; c++) {
        final v = baris[r][c];
        final cell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: c, rowIndex: r),
        );
        cell.value = switch (v) {
          null => TextCellValue(''),
          int x => IntCellValue(x),
          double x => DoubleCellValue(x),
          _ => TextCellValue(v.toString()),
        };
      }
    }
    return Uint8List.fromList(excel.save()!);
  }

  test('template Excel bisa dibaca kembali menjadi produk', () {
    final bytes = ProductImporter.buildTemplateBytes();
    final hasil = ProductImporter.parseExcel(bytes);
    expect(hasil.adaKesalahan, isFalse, reason: hasil.kesalahan.join('\n'));
    expect(hasil.produk, hasLength(3));
    expect(hasil.produk.first.nama, 'Beras Premium 5 kg');
    expect(hasil.produk.first.kategori, 'Sembako');
    expect(hasil.produk.first.hargaBeli, 62000);
    expect(hasil.produk[2].barcode, isNull);
  });

  test('parseExcel menormalkan data dan membaca judul kolom', () {
    final bytes = buatXlsx([
      ['Daftar Barang Warung'],
      [
        'Nama Produk',
        'Kategori',
        'Satuan',
        'Harga Beli (Rp)',
        'Harga Jual (Rp)',
        'Stok',
        'Stok Minimum',
        'Barcode',
      ],
      ['Kopi Sachet', 'minuman', '', 'Rp 1.100', '1.500', 100, '', '111'],
      ['Gula Pasir', 'Kategori Aneh', 'kg', 15000, 17000, 18, 5, ''],
      ['', '', '', '', '', '', '', ''],
    ]);
    final hasil = ProductImporter.parseExcel(bytes);
    expect(hasil.adaKesalahan, isFalse, reason: hasil.kesalahan.join('\n'));
    expect(hasil.produk, hasLength(2));

    final kopi = hasil.produk[0];
    expect(kopi.nama, 'Kopi Sachet');
    expect(kopi.kategori, 'Minuman');
    expect(kopi.satuan, 'pcs');
    expect(kopi.hargaBeli, 1100);
    expect(kopi.hargaJual, 1500);
    expect(kopi.stok, 100);
    expect(kopi.stokMinimum, 5);
    expect(kopi.barcode, '111');

    final gula = hasil.produk[1];
    expect(gula.kategori, 'Lainnya');
    expect(gula.satuan, 'kg');
    expect(gula.barcode, isNull);
  });

  test('parseExcel mendeteksi barcode dobel dan barcode terpakai', () {
    final bytes = buatXlsx([
      [
        'Nama Produk',
        'Kategori',
        'Satuan',
        'Harga Beli',
        'Harga Jual',
        'Stok',
        'Stok Minimum',
        'Barcode',
      ],
      ['Kopi', 'Minuman', 'sachet', 1100, 1500, 10, 2, '111'],
      ['Teh', 'Minuman', 'botol', 4000, 5000, 10, 2, '111'],
    ]);

    final dobel = ProductImporter.parseExcel(bytes);
    expect(dobel.adaKesalahan, isTrue);
    expect(dobel.produk, isEmpty);
    expect(
      dobel.kesalahan.any((k) => k.contains('Barcode "111"')),
      isTrue,
    );

    final bentrok = ProductImporter.parseExcel(
      buatXlsx([
        [
          'Nama Produk',
          'Kategori',
          'Satuan',
          'Harga Beli',
          'Harga Jual',
          'Stok',
          'Stok Minimum',
          'Barcode',
        ],
        ['Kopi', 'Minuman', 'sachet', 1100, 1500, 10, 2, '111'],
      ]),
      barcodeTerpakai: {'111'},
    );
    expect(bentrok.adaKesalahan, isTrue);
    expect(
      bentrok.kesalahan.any((k) => k.contains('sudah dipakai')),
      isTrue,
    );
  });

  test('parseExcel melaporkan baris tidak valid', () {
    final bytes = buatXlsx([
      [
        'Nama Produk',
        'Kategori',
        'Satuan',
        'Harga Beli',
        'Harga Jual',
        'Stok',
        'Stok Minimum',
        'Barcode',
      ],
      ['', 'Minuman', 'botol', 'abc', 5000, -1, 2, ''],
    ]);
    final hasil = ProductImporter.parseExcel(bytes);
    expect(hasil.adaKesalahan, isTrue);
    expect(hasil.produk, isEmpty);
    expect(hasil.kesalahan.any((k) => k.startsWith('Baris 2:')), isTrue);
    expect(hasil.kesalahan.any((k) => k.contains('Nama Produk')), isTrue);
    expect(hasil.kesalahan.any((k) => k.contains('Harga Beli')), isTrue);
    expect(hasil.kesalahan.any((k) => k.contains('Stok harus')), isTrue);
  });

  test('parseExcel menolak file rusak dan judul kolom salah', () {
    final rusak = ProductImporter.parseExcel(Uint8List.fromList([1, 2, 3]));
    expect(rusak.adaKesalahan, isTrue);

    final salah = ProductImporter.parseExcel(
      buatXlsx([
        ['Bukan', 'judul', 'produk'],
        ['A', 'B', 'C'],
      ]),
    );
    expect(salah.adaKesalahan, isTrue);
    expect(salah.kesalahan.first.contains('Judul kolom'), isTrue);
  });
}
