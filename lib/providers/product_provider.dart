import 'package:flutter/foundation.dart';

import '../database/db_helper.dart';
import '../models/product.dart';

class ProductProvider extends ChangeNotifier {
  final DbHelper _db = DbHelper.instance;

  List<Product> _items = [];
  List<Product> _lowStock = [];
  String _query = '';
  String? _kategori;
  bool _loading = false;

  List<Product> get items => _items;
  List<Product> get lowStock => _lowStock;
  String get query => _query;
  String? get kategori => _kategori;
  bool get loading => _loading;

  Future<void> load() async {
    _loading = true;
    notifyListeners();
    _items = await _db.getProducts(query: _query, kategori: _kategori);
    _lowStock = await _db.getLowStock();
    _loading = false;
    notifyListeners();
  }

  /// Hapus pencarian dan filter kategori, lalu muat ulang daftar penuh.
  Future<void> resetFilter() async {
    _query = '';
    _kategori = null;
    await load();
  }

  Future<void> setQuery(String value) async {
    _query = value;
    await load();
  }

  Future<void> setKategori(String? value) async {
    _kategori = value;
    await load();
  }

  Future<Product?> findByBarcode(String code) =>
      _db.getProductByBarcode(code);

  Future<void> add(Product p) async {
    await _db.insertProduct(p);
    await load();
  }

  Future<void> update(Product p) async {
    await _db.updateProduct(p);
    await load();
  }

  Future<void> remove(int id) async {
    await _db.deleteProduct(id);
    await load();
  }
}
