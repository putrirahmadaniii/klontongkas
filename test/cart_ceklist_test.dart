import 'package:flutter_test/flutter_test.dart';
import 'package:klontongkas/models/cart_item.dart';
import 'package:klontongkas/models/product.dart';
import 'package:klontongkas/providers/cart_provider.dart';

Product _produk({required int id, required int harga, int stok = 10}) =>
    Product(
      id: id,
      nama: 'Produk $id',
      kategori: 'Sembako',
      hargaBeli: harga ~/ 2,
      hargaJual: harga,
      stok: stok,
    );

void main() {
  test('totalDari dan jumlahDari hanya menghitung item yang dipilih', () {
    final items = [
      CartItem(product: _produk(id: 1, harga: 15000), qty: 2),
      CartItem(product: _produk(id: 2, harga: 8000), qty: 3),
      CartItem(product: _produk(id: 3, harga: 2500), qty: 1),
    ];
    final dipilih = items.where((i) => i.product.id != 2).toList();

    expect(totalDari(dipilih), 32500);
    expect(jumlahDari(dipilih), 3);
    expect(totalDari(items), 56500);
    expect(jumlahDari(items), 6);
    expect(totalDari(const <CartItem>[]), 0);
    expect(jumlahDari(const <CartItem>[]), 0);
  });

  test('mengurangi jumlah di keranjang mengubah total', () {
    final cart = CartProvider();
    final a = _produk(id: 1, harga: 15000);
    final b = _produk(id: 2, harga: 8000);
    cart.addQty(a, 2);
    cart.addQty(b, 3);
    expect(cart.total, 54000);
    expect(cart.totalQty, 5);

    cart.decrease(a);
    expect(cart.qtyOf(a), 1);
    expect(cart.total, 39000);
    expect(cart.totalQty, 4);

    cart.remove(b);
    expect(cart.items.map((i) => i.product.id), [1]);
    expect(cart.total, 15000);
  });

  test('addQty menolak jumlah yang melebihi sisa stok', () {
    final cart = CartProvider();
    final p = _produk(id: 1, harga: 5000, stok: 2);
    expect(cart.addQty(p, 2), isTrue);
    expect(cart.add(p), isFalse);
    expect(cart.qtyOf(p), 2);
  });
}
