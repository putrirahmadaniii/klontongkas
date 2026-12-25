import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:klontongkas/models/app_transaction.dart';
import 'package:klontongkas/utils/report_exporter.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  test('buildCsv menghasilkan laporan lengkap', () {
    final csv = ReportExporter.buildCsv(
      summary: const ReportSummary(
        jumlahTransaksi: 2,
        omzet: 42000,
        laba: 8000,
      ),
      top: const [
        TopProduct(nama: 'Indomie Goreng', qty: 10, pendapatan: 35000),
        TopProduct(nama: 'Teh "Botol"; 450ml', qty: 1, pendapatan: 5000),
      ],
      trxs: [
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
      ],
      periodeLabel: 'Hari ini, Minggu, 20 Desember 2026',
      dicetak: DateTime(2026, 12, 20, 12, 30),
    );
    // ignore: avoid_print
    print(csv);
    expect(csv.startsWith('\uFEFF'), isTrue);
    expect(csv.contains('Periode;Hari ini, Minggu, 20 Desember 2026'), isTrue);
    expect(csv.contains('Omzet (Rp);42000'), isTrue);
    expect(csv.contains('1;Indomie Goreng;10;35000'), isTrue);
    expect(csv.contains('2;"Teh ""Botol""; 450ml";1;5000'), isTrue);
    expect(csv.contains('1;20/12/2026;10:05;35000;50000;15000'), isTrue);
    expect(csv.contains('Jumlah Transaksi;2'), isTrue);
  });
}
