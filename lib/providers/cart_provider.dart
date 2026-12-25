import 'package:flutter/foundation.dart';

import '../database/db_helper.dart';
import '../models/cart_item.dart';
import '../models/product.dart';

/// Jumlah uang dari sekumpulan item keranjang (mis. hanya item yang diceklis).
int totalDari(Iterable<CartItem> items) =>
    items.fold(0, (s, i) => s + i.subtotal);

/// Total banyaknya barang dari sekumpulan item keranjang.
int jumlahDari(Iterable<CartItem> items) =>
    items.fold(0, (s, i) => s + i.qty);

class CartProvider extends ChangeNotifier {
  final Map<int, CartItem> _items = {};

  List<CartItem> get items => _items.values.toList();
  bool get isEmpty => _items.isEmpty;
  int get totalQty => jumlahDari(_items.values);
  int get total => totalDari(_items.values);

  int qtyOf(Product p) => _items[p.id!]?.qty ?? 0;

  /// Menambah satu barang. Mengembalikan false kalau stok tidak cukup.
  bool add(Product p) => addQty(p, 1);

  /// Menambah [qty] barang sekaligus. Mengembalikan false kalau stok tidak
  /// cukup.
  bool addQty(Product p, int qty) {
    if (qty <= 0) return false;
    final existing = _items[p.id!];
    final current = existing?.qty ?? 0;
    if (current + qty > p.stok) return false;
    if (existing == null) {
      _items[p.id!] = CartItem(product: p, qty: qty);
    } else {
      existing.qty += qty;
    }
    notifyListeners();
    return true;
  }

  void decrease(Product p) {
    final existing = _items[p.id!];
    if (existing == null) return;
    if (existing.qty <= 1) {
      _items.remove(p.id!);
    } else {
      existing.qty--;
    }
    notifyListeners();
  }

  void remove(Product p) {
    _items.remove(p.id!);
    notifyListeners();
  }

  void clear() {
    _items.clear();
    notifyListeners();
  }

  /// Simpan transaksi ke database, kosongkan keranjang, kembalikan id transaksi.
  ///
  /// [items] adalah barang yang diceklis untuk dibeli; kalau tidak diisi,
  /// semua barang di keranjang ikut disimpan.
  Future<int> checkout(int bayar, {List<CartItem>? items}) async {
    final dipilih = items ?? this.items;
    if (dipilih.isEmpty) {
      throw StateError('Tidak ada barang yang dipilih untuk dibayar.');
    }
    final id = await DbHelper.instance.saveTransaction(dipilih, bayar);
    clear();
    return id;
  }
}
