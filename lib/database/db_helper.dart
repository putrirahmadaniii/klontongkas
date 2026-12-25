import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/app_transaction.dart';
import '../models/cart_item.dart';
import '../models/product.dart';

class DbHelper {
  DbHelper._();
  static final DbHelper instance = DbHelper._();

  Database? _db;

  Future<Database> get database async => _db ??= await _open();

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), 'klontongkas.db');
    return openDatabase(
      path,
      version: 2,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  /// v1 -> v2: tambah kolom barcode pada produk.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE products ADD COLUMN barcode TEXT');
      await db.execute(
        'CREATE UNIQUE INDEX idx_products_barcode ON products (barcode)',
      );
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE products (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nama TEXT NOT NULL,
        kategori TEXT NOT NULL,
        barcode TEXT,
        satuan TEXT NOT NULL DEFAULT 'pcs',
        harga_beli INTEGER NOT NULL,
        harga_jual INTEGER NOT NULL,
        stok INTEGER NOT NULL,
        stok_minimum INTEGER NOT NULL DEFAULT 5
      )
    ''');
    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        tanggal TEXT NOT NULL,
        total INTEGER NOT NULL,
        bayar INTEGER NOT NULL,
        kembalian INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE transaction_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        transaction_id INTEGER NOT NULL,
        product_id INTEGER,
        nama_produk TEXT NOT NULL,
        harga_jual INTEGER NOT NULL,
        harga_beli INTEGER NOT NULL,
        qty INTEGER NOT NULL,
        FOREIGN KEY (transaction_id) REFERENCES transactions (id)
      )
    ''');
    await db.execute(
      'CREATE UNIQUE INDEX idx_products_barcode ON products (barcode)',
    );
    await _seed(db);
  }

  /// Data contoh supaya aplikasi langsung bisa didemokan.
  Future<void> _seed(Database db) async {
    const sample = <Product>[
      Product(nama: 'Beras Premium 5 kg', kategori: 'Sembako', satuan: 'karung', hargaBeli: 62000, hargaJual: 68000, stok: 12, stokMinimum: 3),
      Product(nama: 'Minyak Goreng 1 L', kategori: 'Sembako', satuan: 'botol', hargaBeli: 15500, hargaJual: 17500, stok: 24, stokMinimum: 6),
      Product(nama: 'Gula Pasir 1 kg', kategori: 'Sembako', satuan: 'kg', hargaBeli: 15000, hargaJual: 17000, stok: 18, stokMinimum: 5),
      Product(nama: 'Telur Ayam', kategori: 'Sembako', satuan: 'butir', hargaBeli: 2200, hargaJual: 2600, stok: 60, stokMinimum: 15),
      Product(nama: 'Indomie Goreng', kategori: 'Mie & Makanan Instan', hargaBeli: 2900, hargaJual: 3500, stok: 80, stokMinimum: 20),
      Product(nama: 'Mie Sedaap Soto', kategori: 'Mie & Makanan Instan', hargaBeli: 2800, hargaJual: 3300, stok: 4, stokMinimum: 15),
      Product(nama: 'Teh Botol 450 ml', kategori: 'Minuman', satuan: 'botol', hargaBeli: 4000, hargaJual: 5000, stok: 30, stokMinimum: 8),
      Product(nama: 'Air Mineral 600 ml', kategori: 'Minuman', satuan: 'botol', hargaBeli: 2200, hargaJual: 3000, stok: 48, stokMinimum: 12),
      Product(nama: 'Kopi Sachet', kategori: 'Minuman', satuan: 'sachet', hargaBeli: 1100, hargaJual: 1500, stok: 100, stokMinimum: 25),
      Product(nama: 'Chitato 68 g', kategori: 'Makanan Ringan', hargaBeli: 8500, hargaJual: 10000, stok: 15, stokMinimum: 5),
      Product(nama: 'Sabun Mandi', kategori: 'Kebutuhan Rumah', hargaBeli: 3000, hargaJual: 4000, stok: 20, stokMinimum: 6),
      Product(nama: 'Deterjen 800 g', kategori: 'Kebutuhan Rumah', satuan: 'bungkus', hargaBeli: 17000, hargaJual: 19500, stok: 3, stokMinimum: 4),
    ];
    final batch = db.batch();
    for (final p in sample) {
      batch.insert('products', p.toMap());
    }
    await batch.commit(noResult: true);
  }

  // ---------------------------------------------------------------- Produk

  Future<List<Product>> getProducts({String query = '', String? kategori}) async {
    final db = await database;
    final where = <String>[];
    final args = <Object?>[];
    if (query.trim().isNotEmpty) {
      where.add('nama LIKE ?');
      args.add('%${query.trim()}%');
    }
    if (kategori != null) {
      where.add('kategori = ?');
      args.add(kategori);
    }
    final rows = await db.query(
      'products',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'nama COLLATE NOCASE',
    );
    return rows.map(Product.fromMap).toList();
  }

  Future<Product?> getProductByBarcode(String barcode) async {
    final db = await database;
    final rows = await db.query(
      'products',
      where: 'barcode = ?',
      whereArgs: [barcode],
      limit: 1,
    );
    return rows.isEmpty ? null : Product.fromMap(rows.first);
  }

  Future<List<Product>> getLowStock() async {
    final db = await database;
    final rows = await db.query(
      'products',
      where: 'stok <= stok_minimum',
      orderBy: 'stok ASC',
    );
    return rows.map(Product.fromMap).toList();
  }

  Future<int> insertProduct(Product p) async {
    final db = await database;
    return db.insert('products', p.toMap());
  }

  Future<void> updateProduct(Product p) async {
    final db = await database;
    await db.update('products', p.toMap(), where: 'id = ?', whereArgs: [p.id]);
  }

  Future<void> deleteProduct(int id) async {
    final db = await database;
    await db.delete('products', where: 'id = ?', whereArgs: [id]);
  }

  /// Semua barcode yang sudah terpakai produk (untuk validasi import).
  Future<Set<String>> getAllBarcodes() async {
    final db = await database;
    final rows = await db.query(
      'products',
      columns: ['barcode'],
      where: "barcode IS NOT NULL AND barcode != ''",
    );
    return rows.map((r) => r['barcode'] as String).toSet();
  }

  /// Menyimpan banyak produk sekaligus dalam satu transaksi database.
  Future<void> insertProducts(List<Product> products) async {
    if (products.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final p in products) {
        batch.insert('products', p.toMap());
      }
      await batch.commit(noResult: true);
    });
  }

  // ------------------------------------------------------------- Transaksi

  /// Menyimpan transaksi dan mengurangi stok dalam satu transaksi database.
  Future<int> saveTransaction(List<CartItem> items, int bayar) async {
    final db = await database;
    final total = items.fold<int>(0, (s, i) => s + i.subtotal);
    return db.transaction<int>((txn) async {
      final trxId = await txn.insert('transactions', {
        'tanggal': DateTime.now().toIso8601String(),
        'total': total,
        'bayar': bayar,
        'kembalian': bayar - total,
      });
      for (final item in items) {
        await txn.insert('transaction_items', {
          'transaction_id': trxId,
          'product_id': item.product.id,
          'nama_produk': item.product.nama,
          'harga_jual': item.product.hargaJual,
          'harga_beli': item.product.hargaBeli,
          'qty': item.qty,
        });
        await txn.rawUpdate(
          'UPDATE products SET stok = stok - ? WHERE id = ?',
          [item.qty, item.product.id],
        );
      }
      return trxId;
    });
  }

  Future<List<AppTransaction>> getTransactions({int limit = 200}) async {
    final db = await database;
    final rows = await db.query('transactions', orderBy: 'tanggal DESC', limit: limit);
    return rows.map(AppTransaction.fromMap).toList();
  }

  /// Semua transaksi pada rentang [from, to), urut dari yang paling awal.
  Future<List<AppTransaction>> getTransactionsBetween(
    DateTime from,
    DateTime to,
  ) async {
    final db = await database;
    final rows = await db.query(
      'transactions',
      where: 'tanggal >= ? AND tanggal < ?',
      whereArgs: [from.toIso8601String(), to.toIso8601String()],
      orderBy: 'tanggal ASC',
    );
    return rows.map(AppTransaction.fromMap).toList();
  }

  Future<List<TrxItem>> getTransactionItems(int trxId) async {
    final db = await database;
    final rows = await db.query(
      'transaction_items',
      where: 'transaction_id = ?',
      whereArgs: [trxId],
    );
    return rows.map(TrxItem.fromMap).toList();
  }

  // --------------------------------------------------------------- Laporan

  /// Rentang waktu [from, to): from termasuk, to tidak termasuk.
  Future<ReportSummary> getSummary(DateTime from, DateTime to) async {
    final db = await database;
    final args = [from.toIso8601String(), to.toIso8601String()];

    final t = await db.rawQuery(
      'SELECT COUNT(*) AS jml, COALESCE(SUM(total), 0) AS omzet '
      'FROM transactions WHERE tanggal >= ? AND tanggal < ?',
      args,
    );
    final l = await db.rawQuery(
      'SELECT COALESCE(SUM((ti.harga_jual - ti.harga_beli) * ti.qty), 0) AS laba '
      'FROM transaction_items ti '
      'JOIN transactions tr ON tr.id = ti.transaction_id '
      'WHERE tr.tanggal >= ? AND tr.tanggal < ?',
      args,
    );
    return ReportSummary(
      jumlahTransaksi: (t.first['jml'] as num).toInt(),
      omzet: (t.first['omzet'] as num).toInt(),
      laba: (l.first['laba'] as num).toInt(),
    );
  }

  Future<List<TopProduct>> getTopProducts(DateTime from, DateTime to, {int limit = 5}) async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT ti.nama_produk AS nama, SUM(ti.qty) AS qty, '
      'SUM(ti.harga_jual * ti.qty) AS pendapatan '
      'FROM transaction_items ti '
      'JOIN transactions tr ON tr.id = ti.transaction_id '
      'WHERE tr.tanggal >= ? AND tr.tanggal < ? '
      'GROUP BY ti.nama_produk ORDER BY qty DESC LIMIT ?',
      [from.toIso8601String(), to.toIso8601String(), limit],
    );
    return rows
        .map((r) => TopProduct(
              nama: r['nama'] as String,
              qty: (r['qty'] as num).toInt(),
              pendapatan: (r['pendapatan'] as num).toInt(),
            ))
        .toList();
  }
}
