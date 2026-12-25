class Product {
  final int? id;
  final String nama;
  final String kategori;
  final String? barcode;
  final String satuan;
  final int hargaBeli;
  final int hargaJual;
  final int stok;
  final int stokMinimum;

  const Product({
    this.id,
    required this.nama,
    required this.kategori,
    this.barcode,
    this.satuan = 'pcs',
    required this.hargaBeli,
    required this.hargaJual,
    required this.stok,
    this.stokMinimum = 5,
  });

  bool get stokMenipis => stok <= stokMinimum;
  bool get habis => stok <= 0;
  int get laba => hargaJual - hargaBeli;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'nama': nama,
        'kategori': kategori,
        'barcode': barcode,
        'satuan': satuan,
        'harga_beli': hargaBeli,
        'harga_jual': hargaJual,
        'stok': stok,
        'stok_minimum': stokMinimum,
      };

  factory Product.fromMap(Map<String, Object?> m) => Product(
        id: m['id'] as int?,
        nama: m['nama'] as String,
        kategori: m['kategori'] as String,
        barcode: m['barcode'] as String?,
        satuan: (m['satuan'] as String?) ?? 'pcs',
        hargaBeli: (m['harga_beli'] as num).toInt(),
        hargaJual: (m['harga_jual'] as num).toInt(),
        stok: (m['stok'] as num).toInt(),
        stokMinimum: (m['stok_minimum'] as num).toInt(),
      );
}
