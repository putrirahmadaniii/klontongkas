class TrxItem {
  final String namaProduk;
  final int hargaJual;
  final int hargaBeli;
  final int qty;

  const TrxItem({
    required this.namaProduk,
    required this.hargaJual,
    required this.hargaBeli,
    required this.qty,
  });

  int get subtotal => hargaJual * qty;

  factory TrxItem.fromMap(Map<String, Object?> m) => TrxItem(
        namaProduk: m['nama_produk'] as String,
        hargaJual: (m['harga_jual'] as num).toInt(),
        hargaBeli: (m['harga_beli'] as num).toInt(),
        qty: (m['qty'] as num).toInt(),
      );
}

class AppTransaction {
  final int id;
  final DateTime tanggal;
  final int total;
  final int bayar;
  final int kembalian;

  const AppTransaction({
    required this.id,
    required this.tanggal,
    required this.total,
    required this.bayar,
    required this.kembalian,
  });

  factory AppTransaction.fromMap(Map<String, Object?> m) => AppTransaction(
        id: m['id'] as int,
        tanggal: DateTime.parse(m['tanggal'] as String),
        total: (m['total'] as num).toInt(),
        bayar: (m['bayar'] as num).toInt(),
        kembalian: (m['kembalian'] as num).toInt(),
      );
}

class ReportSummary {
  final int jumlahTransaksi;
  final int omzet;
  final int laba;

  const ReportSummary({
    required this.jumlahTransaksi,
    required this.omzet,
    required this.laba,
  });
}

class TopProduct {
  final String nama;
  final int qty;
  final int pendapatan;

  const TopProduct({
    required this.nama,
    required this.qty,
    required this.pendapatan,
  });
}
