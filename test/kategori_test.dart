import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klontongkas/theme/app_theme.dart';
import 'package:klontongkas/utils/format.dart';
import 'package:klontongkas/widgets/category_icon_bar.dart';
import 'package:klontongkas/widgets/money_flow_tile.dart';
import 'package:klontongkas/widgets/swipe_kategori_area.dart';

void main() {
  test('kategoriSesudah berputar dari Semua sampai kembali ke Semua', () {
    expect(kategoriSesudah(null), 'Sembako');
    expect(kategoriSesudah('Sembako'), 'Minuman');
    expect(kategoriSesudah('Minuman'), 'Makanan Ringan');
    expect(kategoriSesudah('Lainnya'), isNull);
  });

  test('kategoriSebelum berputar dari Semua ke kategori terakhir', () {
    expect(kategoriSebelum(null), 'Lainnya');
    expect(kategoriSebelum('Lainnya'), 'Kebutuhan Rumah');
    expect(kategoriSebelum('Minuman'), 'Sembako');
    expect(kategoriSebelum('Sembako'), isNull);
  });

  test('kategori yang tidak dikenal tetap dipetakan ke kategori valid', () {
    expect(kategoriSesudah('Entah'), 'Sembako');
    expect(kategoriSebelum('Entah'), 'Lainnya');
  });

  test('warna uang masuk dan uang keluar berbeda di mode terang & gelap', () {
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      final masuk = warnaUangMasuk(theme);
      final keluar = warnaUangKeluar(theme);
      expect(masuk, isNot(keluar));
      expect(masuk.g, greaterThan(masuk.r));
      expect(keluar.r, greaterThan(keluar.g));
    }
  });

  testWidgets('MoneyFlowTile menampilkan label dan nominal uang masuk/keluar',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Column(
            children: [
              MoneyFlowTile(
                masuk: true,
                label: 'Uang Masuk',
                keterangan: 'Dibayar',
                amount: 50000,
              ),
              MoneyFlowTile(
                masuk: false,
                label: 'Uang Keluar',
                keterangan: 'Kembalian',
                amount: 15000,
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Uang Masuk (Dibayar)'), findsOneWidget);
    expect(find.text('Uang Keluar (Kembalian)'), findsOneWidget);
    expect(find.text(rupiah(50000)), findsOneWidget);
    expect(find.text(rupiah(15000)), findsOneWidget);
  });

  testWidgets('geser daftar produk kiri/kanan mengganti kategori filter',
      (tester) async {
    String? pilihan = null;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: StatefulBuilder(
          builder: (context, setState) {
            return Scaffold(
              body: Column(
                children: [
                  Text(pilihan ?? 'Semua'),
                  Expanded(
                    child: SwipeKategoriArea(
                      onNext: () => setState(
                        () => pilihan = kategoriSesudah(pilihan),
                      ),
                      onPrev: () => setState(
                        () => pilihan = kategoriSebelum(pilihan),
                      ),
                      child: const Center(child: Text('Daftar produk')),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );

    // Geser ke kiri = kategori berikutnya.
    await tester.fling(
      find.byType(SwipeKategoriArea),
      const Offset(-220, 0),
      1000,
    );
    await tester.pumpAndSettle();
    expect(find.text('Sembako'), findsOneWidget);

    await tester.fling(
      find.byType(SwipeKategoriArea),
      const Offset(-220, 0),
      1000,
    );
    await tester.pumpAndSettle();
    expect(find.text('Minuman'), findsOneWidget);

    // Geser ke kanan = kategori sebelumnya.
    await tester.fling(
      find.byType(SwipeKategoriArea),
      const Offset(220, 0),
      1000,
    );
    await tester.pumpAndSettle();
    expect(find.text('Sembako'), findsOneWidget);

    await tester.fling(
      find.byType(SwipeKategoriArea),
      const Offset(220, 0),
      1000,
    );
    await tester.pumpAndSettle();
    expect(find.text('Semua'), findsOneWidget);

    // Dari Semua, geser ke kanan berputar ke kategori terakhir.
    await tester.fling(
      find.byType(SwipeKategoriArea),
      const Offset(220, 0),
      1000,
    );
    await tester.pumpAndSettle();
    expect(find.text('Lainnya'), findsOneWidget);
  });

  testWidgets('geseran kecil tidak mengganti kategori', (tester) async {
    var next = 0;
    var prev = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SwipeKategoriArea(
            onNext: () => next++,
            onPrev: () => prev++,
            child: const SizedBox.expand(child: Center(child: Text('Produk'))),
          ),
        ),
      ),
    );

    await tester.drag(find.text('Produk'), const Offset(20, 0));
    await tester.pumpAndSettle();
    expect(next, 0);
    expect(prev, 0);
  });

  testWidgets('CategoryIconBar menampilkan kategori dan bisa diketuk',
      (tester) async {
    String? dipilih;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: CategoryIconBar(
            selected: 'Minuman',
            onSelected: (k) => dipilih = k,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Semua'), findsOneWidget);
    expect(find.text('Minuman'), findsOneWidget);
    await tester.tap(find.text('Sembako'));
    await tester.pump();
    expect(dipilih, 'Sembako');
  });
}
