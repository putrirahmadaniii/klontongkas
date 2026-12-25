import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/cart_item.dart';
import '../models/product.dart';
import '../providers/cart_provider.dart';
import '../providers/product_provider.dart';
import '../utils/format.dart';
import '../widgets/barcode_scanner_panel.dart';
import '../widgets/category_icon_bar.dart';
import '../widgets/money_flow_tile.dart';
import '../widgets/product_avatar.dart';
import '../widgets/swipe_kategori_area.dart';

class CashierScreen extends StatefulWidget {
  const CashierScreen({super.key});

  @override
  State<CashierScreen> createState() => _CashierScreenState();
}

class _CashierScreenState extends State<CashierScreen> {
  final _searchCtrl = TextEditingController();
  final _scannerKey = GlobalKey<BarcodeScannerPanelState>();

  @override
  void initState() {
    super.initState();
    // Mulai dari daftar penuh setiap kali membuka kasir.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ProductProvider>().resetFilter();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _tambah(Product p) {
    final ok = context.read<CartProvider>().add(p);
    if (!ok) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text('Stok ${p.nama} tidak cukup (sisa ${p.stok}).'),
          ),
        );
    }
  }

  Future<ScanResult> _onScan(String code) async {
    final pp = context.read<ProductProvider>();
    final cart = context.read<CartProvider>();
    final p = await pp.findByBarcode(code);
    if (!mounted) return const ScanResult('Dibatalkan.', false, neutral: true);
    if (p == null) return ScanResult('Barcode $code belum terdaftar.', false);
    if (p.habis) return ScanResult('${p.nama} stoknya habis.', false);
    if (cart.qtyOf(p) >= p.stok) {
      return ScanResult('Stok ${p.nama} tidak cukup (sisa ${p.stok}).', false);
    }

    // Hentikan kamera dulu supaya barcode lain tidak ikut terbaca selama
    // pengguna memastikan barang yang benar dan memilih jumlahnya.
    await _scannerKey.currentState?.pauseScanning();
    if (!mounted) return const ScanResult('Dibatalkan.', false, neutral: true);

    final jumlah = await showDialog<int>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ScanConfirmDialog(
        product: p,
        qtySekarang: cart.qtyOf(p),
      ),
    );
    if (!mounted) return const ScanResult('Dibatalkan.', false, neutral: true);

    if (jumlah == null || jumlah <= 0) {
      await _scannerKey.currentState?.resumeScanning();
      return const ScanResult(
        'Scan dibatalkan. Barang tidak ditambahkan.',
        false,
        neutral: true,
      );
    }

    final ok = cart.addQty(p, jumlah);
    await _scannerKey.currentState?.resumeScanning();
    if (!ok) {
      return ScanResult('Stok ${p.nama} tidak cukup (sisa ${p.stok}).', false);
    }
    return ScanResult(
      '${p.nama} x$jumlah ditambahkan (jumlah ${cart.qtyOf(p)})',
      true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final products = context.watch<ProductProvider>();
    final cart = context.watch<CartProvider>();
    final scheme = Theme.of(context).colorScheme;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final scanHeight =
        (screenHeight * 0.36).clamp(240.0, 300.0).toDouble();
    final hasFilter =
        products.query.trim().isNotEmpty || products.kategori != null;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: BarcodeScannerPanel(
            key: _scannerKey,
            height: scanHeight,
            onCode: _onScan,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: TextField(
            controller: _searchCtrl,
            style: const TextStyle(fontSize: 17),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Cari nama barang...',
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              prefixIcon: const Icon(Icons.search_rounded, size: 26),
              suffixIcon: _searchCtrl.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Hapus pencarian',
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () {
                        _searchCtrl.clear();
                        products.setQuery('');
                      },
                    ),
            ),
            onChanged: (v) {
              setState(() {});
              products.setQuery(v);
            },
          ),
        ),
        CategoryIconBar(
          selected: products.kategori,
          onSelected: (k) => products.setKategori(k),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 4, 22, 0),
          child: Row(
            children: [
              Icon(
                Icons.swipe_rounded,
                size: 16,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Geser daftar produk ke kiri/kanan untuk ganti kategori.',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: SwipeKategoriArea(
                  onNext: () => products.setKategori(
                    kategoriSesudah(products.kategori),
                  ),
                  onPrev: () => products.setKategori(
                    kategoriSebelum(products.kategori),
                  ),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOut,
                    switchOutCurve: Curves.easeIn,
                    child: KeyedSubtree(
                      key: ValueKey('produk-${products.kategori ?? "semua"}'),
                      child: products.items.isEmpty
                          ? _EmptyProducts(hasFilter: hasFilter)
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
                              itemCount: products.items.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (_, i) {
                                final p = products.items[i];
                                return _CashierProductCard(
                                  product: p,
                                  qty: cart.qtyOf(p),
                                  onAdd: () => _tambah(p),
                                );
                              },
                            ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 10,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder: (child, animation) => SizeTransition(
                    sizeFactor: animation,
                    // ignore: deprecated_member_use
                    axisAlignment: -1,
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: cart.isEmpty
                      ? const SizedBox.shrink(key: ValueKey('cart-empty'))
                      : _CartBar(
                          key: const ValueKey('cart-bar'),
                          cart: cart,
                          onTap: () => _bukaKeranjang(context),
                        ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _bukaKeranjang(BuildContext context) async {
    // Kamera dihentikan sementara selama keranjang/dialog pembayaran terbuka
    // supaya barang di depan kamera tidak ikut ter-scan.
    await _scannerKey.currentState?.pauseScanning();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const _CartSheet(),
    );
    if (!mounted) return;
    await _scannerKey.currentState?.resumeScanning();
  }
}

class _ScanConfirmDialog extends StatefulWidget {
  final Product product;
  final int qtySekarang;

  const _ScanConfirmDialog({
    required this.product,
    required this.qtySekarang,
  });

  @override
  State<_ScanConfirmDialog> createState() => _ScanConfirmDialogState();
}

class _ScanConfirmDialogState extends State<_ScanConfirmDialog> {
  int _qty = 1;

  int get _maxQty {
    final sisa = widget.product.stok - widget.qtySekarang;
    return sisa < 1 ? 1 : sisa;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final product = widget.product;
    final qtySekarang = widget.qtySekarang;

    return AlertDialog(
      scrollable: true,
      icon: ProductAvatar(kategori: product.kategori, size: 64),
      title: Text(
        product.nama,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          height: 1.2,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Barang ini yang terbaca?',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              rupiah(product.hargaJual),
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: scheme.primary,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Stok ${product.stok} ${product.satuan}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          if (qtySekarang > 0) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Sudah di keranjang: $qtySekarang',
                style: TextStyle(
                  color: scheme.onPrimaryContainer,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Text(
                  'Jumlah beli',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _QtyStepButton(
                      icon: Icons.remove_rounded,
                      filled: false,
                      onPressed:
                          _qty > 1 ? () => setState(() => _qty--) : null,
                    ),
                    SizedBox(
                      width: 68,
                      child: Text(
                        '$_qty',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                        ),
                      ),
                    ),
                    _QtyStepButton(
                      icon: Icons.add_rounded,
                      filled: true,
                      onPressed: _qty < _maxQty
                          ? () => setState(() => _qty++)
                          : null,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Maksimal $_maxQty (sisa stok)',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Subtotal: ${rupiah(product.hargaJual * _qty)}',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: scheme.primary,
            ),
          ),
        ],
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: TextButton.styleFrom(
            minimumSize: const Size(96, 56),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          child: const Text('Batal'),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.pop(context, _qty),
          icon: const Icon(Icons.add_shopping_cart_rounded, size: 24),
          label: Text(_qty > 1 ? 'Tambahkan $_qty' : 'Tambahkan'),
          style: FilledButton.styleFrom(
            minimumSize: const Size(160, 56),
            textStyle: const TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class _QtyStepButton extends StatelessWidget {
  final IconData icon;
  final bool filled;
  final VoidCallback? onPressed;

  const _QtyStepButton({
    required this.icon,
    required this.filled,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(15),
    );
    const size = Size(54, 54);

    return SizedBox(
      width: 54,
      height: 54,
      child: filled
          ? FilledButton(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                minimumSize: size,
                padding: EdgeInsets.zero,
                shape: shape,
              ),
              child: Icon(icon, size: 29),
            )
          : OutlinedButton(
              onPressed: onPressed,
              style: OutlinedButton.styleFrom(
                minimumSize: size,
                padding: EdgeInsets.zero,
                shape: shape,
              ),
              child: Icon(icon, size: 29),
            ),
    );
  }
}

class _EmptyProducts extends StatelessWidget {
  final bool hasFilter;

  const _EmptyProducts({required this.hasFilter});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 20, 32, 96),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hasFilter ? Icons.search_off_rounded : Icons.inventory_2_outlined,
              size: 68,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 14),
            Text(
              hasFilter ? 'Barang tidak ditemukan' : 'Belum ada barang',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              hasFilter
                  ? 'Coba kata kunci lain, pilih kategori lain, atau scan barcode barang.'
                  : 'Tambahkan produk lewat tab Produk terlebih dahulu.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CartBar extends StatelessWidget {
  final CartProvider cart;
  final VoidCallback onTap;

  const _CartBar({super.key, required this.cart, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      elevation: 8,
      color: scheme.primary,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: scheme.onPrimary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(
                  Icons.shopping_basket_rounded,
                  color: scheme.onPrimary,
                  size: 30,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.onPrimary,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${cart.totalQty} barang',
                        style: TextStyle(
                          color: scheme.primary,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        rupiah(cart.total),
                        style: TextStyle(
                          color: scheme.onPrimary,
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: scheme.onPrimary,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Lihat',
                      style: TextStyle(
                        color: scheme.primary,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.arrow_forward_rounded,
                      color: scheme.primary,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CashierProductCard extends StatelessWidget {
  final Product product;
  final int qty;
  final VoidCallback onAdd;

  const _CashierProductCard({
    required this.product,
    required this.qty,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final habis = product.habis;
    final menipis = product.stokMenipis;

    return Card(
      color: habis
          ? scheme.surfaceContainerHighest.withValues(alpha: 0.45)
          : null,
      child: Semantics(
        button: !habis,
        enabled: !habis,
        label: habis
            ? '${product.nama}, stok habis'
            : 'Tambah ${product.nama} ke keranjang',
        child: InkWell(
          onTap: habis ? null : onAdd,
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Row(
              children: [
                ProductAvatar(kategori: product.kategori, size: 52),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.nama,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          color: habis ? scheme.onSurfaceVariant : null,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        rupiah(product.hargaJual),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: habis ? scheme.onSurfaceVariant : scheme.primary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(
                            Icons.inventory_2_outlined,
                            size: 15,
                            color: menipis
                                ? scheme.error
                                : scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'Stok ${product.stok} ${product.satuan}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight:
                                    menipis ? FontWeight.w700 : FontWeight.w500,
                                color: menipis
                                    ? scheme.error
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                if (habis)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.errorContainer,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'Habis',
                      style: TextStyle(
                        color: scheme.onErrorContainer,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  )
                else
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (qty > 0) ...[
                        Container(
                          width: 48,
                          height: 48,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'x$qty',
                              style: TextStyle(
                                color: scheme.onPrimaryContainer,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                height: 1.1,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Icon(
                          Icons.add_rounded,
                          color: scheme.onPrimary,
                          size: 30,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CartSheet extends StatefulWidget {
  const _CartSheet();

  @override
  State<_CartSheet> createState() => _CartSheetState();
}

class _CartSheetState extends State<_CartSheet> {
  final _bayarCtrl = TextEditingController();
  final Set<int> _tanpaCeklis = {};
  bool _saving = false;
  String? _warning;

  @override
  void dispose() {
    _bayarCtrl.dispose();
    super.dispose();
  }

  int get _bayar =>
      int.tryParse(_bayarCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  void _setBayar(int v) {
    setState(() => _bayarCtrl.text = v.toString());
  }

  bool _diceklis(CartItem item) =>
      !_tanpaCeklis.contains(item.product.id);

  void _toggleCeklis(CartItem item) {
    setState(() {
      final id = item.product.id!;
      if (!_tanpaCeklis.add(id)) _tanpaCeklis.remove(id);
      if (_warning != null) _warning = null;
    });
  }

  Future<void> _kosongkan(CartProvider cart) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final scheme = Theme.of(ctx).colorScheme;
        return AlertDialog(
          title: const Text('Kosongkan keranjang?'),
          content: const Text('Semua barang di keranjang akan dihapus.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(
                backgroundColor: scheme.error,
                foregroundColor: scheme.onError,
              ),
              child: const Text('Kosongkan'),
            ),
          ],
        );
      },
    );
    if (ok == true) cart.clear();
  }

  Future<void> _bayarSekarang(
    CartProvider cart,
    List<CartItem> dipilih,
  ) async {
    final total = totalDari(dipilih);
    final bayar = _bayar;
    if (dipilih.isEmpty || bayar < total) return;

    setState(() => _saving = true);
    final kembalian = bayar - total;
    await cart.checkout(bayar, items: dipilih);
    if (!mounted) return;
    await context.read<ProductProvider>().load();
    if (!mounted) return;

    final navigator = Navigator.of(context);
    await showDialog<void>(
      context: navigator.overlay!.context,
      builder: (ctx) {
        final t = Theme.of(ctx);
        final c = t.colorScheme;
        final hijau = warnaUangMasuk(t);
        return AlertDialog(
          icon: Container(
            width: 66,
            height: 66,
            decoration: BoxDecoration(
              color: hijau.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.check_rounded,
              color: hijau,
              size: 40,
            ),
          ),
          title: const Text('Transaksi Berhasil'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Total belanja',
                style: t.textTheme.bodyMedium?.copyWith(
                  color: c.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  rupiah(total),
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: c.onSurface,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              MoneyFlowTile(
                masuk: true,
                label: 'Uang Masuk',
                keterangan: 'Dibayar',
                amount: bayar,
                amountSize: 24,
                labelSize: 14,
              ),
              const SizedBox(height: 8),
              MoneyFlowTile(
                masuk: false,
                label: 'Uang Keluar',
                keterangan: 'Kembalian',
                amount: kembalian,
                amountSize: 30,
                labelSize: 15,
              ),
            ],
          ),
          actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              child: const Text('Selesai'),
            ),
          ],
        );
      },
    );
    // Tutup lembar keranjang setelah dialog sukses ditutup; kamera baru
    // dinyalakan lagi oleh pemanggil setelah lembar ini tertutup.
    if (mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final cart = context.watch<CartProvider>();

    // Keranjang dikosongkan dari luar (mis. semua item dihapus) -> tutup sheet.
    if (cart.isEmpty && !_saving) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
      });
      return const SizedBox(height: 120);
    }

    final items = cart.items;
    final dipilih = items.where(_diceklis).toList();
    final total = totalDari(dipilih);
    final totalQty = jumlahDari(dipilih);
    final adaTidakDiceklis = items.length != dipilih.length;
    final kosongPilihan = dipilih.isEmpty;
    final bayar = _bayar;
    final kurang = bayar < total;
    final kembalian = bayar - total;
    final ringkasJumlah = kosongPilihan
        ? 'Belum ada barang yang diceklis'
        : (dipilih.length == items.length
            ? '$totalQty barang'
            : '$totalQty barang dipilih (${dipilih.length} dari ${items.length} item)');
    final bisaBayar = !kosongPilihan && !kurang && !_saving;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isDark = theme.brightness == Brightness.dark;
    final masukColor = warnaUangMasuk(theme);

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Keranjang', style: theme.textTheme.titleLarge),
                ),
                TextButton.icon(
                  onPressed: _saving ? null : () => _kosongkan(cart),
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Kosongkan'),
                ),
              ],
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.fact_check_outlined,
                    size: 19,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Ceklis barang dan jumlah yang dibeli. Barang yang tidak diceklis tidak dihitung.',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                if (adaTidakDiceklis)
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () => setState(() {
                              _tanpaCeklis.clear();
                              _warning = null;
                            }),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      textStyle: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: const Text('Ceklis semua'),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            ...items.map(
              (item) => _CartLine(
                key: ValueKey('cart-line-${item.product.id}'),
                item: item,
                diceklis: _diceklis(item),
                onToggle: _saving ? null : () => _toggleCeklis(item),
                onMinus: () {
                  setState(() {
                    if (_warning != null) _warning = null;
                    if (item.qty <= 1) {
                      _tanpaCeklis.remove(item.product.id);
                    }
                  });
                  cart.decrease(item.product);
                },
                onPlus: () {
                  if (!cart.add(item.product)) {
                    setState(() {
                      _warning =
                          'Stok ${item.product.nama} tidak cukup (sisa ${item.product.stok}).';
                    });
                  } else if (_warning != null) {
                    setState(() => _warning = null);
                  }
                },
              ),
            ),
            if (_warning != null) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: scheme.error.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      color: scheme.error,
                      size: 23,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        _warning!,
                        style: TextStyle(
                          color: scheme.error,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Total',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              rupiah(total),
                              style: TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                                color: scheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    ringkasJumlah,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: scheme.onPrimaryContainer.withValues(alpha: 0.78),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (kosongPilihan) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: scheme.primary.withValues(alpha: 0.3),
                    width: 1.2,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.check_box_outline_blank_rounded,
                      color: scheme.primary,
                      size: 28,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Ceklis minimal satu barang yang dibeli sebelum membayar.',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              Row(
                children: [
                  Icon(
                    Icons.south_west_rounded,
                    size: 22,
                    color: masukColor,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Uang Masuk (Dibayar)',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: masukColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _bayarCtrl,
                keyboardType: TextInputType.number,
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: masukColor,
                ),
                decoration: InputDecoration(
                  hintText: '0',
                  hintStyle: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    color: masukColor.withValues(alpha: 0.4),
                  ),
                  prefixText: 'Rp ',
                  prefixStyle: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: masukColor,
                  ),
                  fillColor: masukColor.withValues(alpha: isDark ? 0.14 : 0.08),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: masukColor.withValues(alpha: 0.5),
                      width: 1.6,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: masukColor, width: 2.4),
                  ),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _MoneyChip(
                    label: 'Uang pas',
                    onPressed: () => _setBayar(total),
                  ),
                  for (final n in [10000, 20000, 50000, 100000])
                    _MoneyChip(
                      label: rupiah(n),
                      onPressed: () => _setBayar(n),
                    ),
                ],
              ),
              if (bayar > 0) ...[
                const SizedBox(height: 14),
                if (kurang)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.error.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: scheme.error.withValues(alpha: 0.45),
                        width: 1.3,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          color: scheme.error,
                          size: 26,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            'Uang masih kurang',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: scheme.error,
                            ),
                          ),
                        ),
                        Text(
                          rupiah(-kembalian),
                          style: TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                            color: scheme.error,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  MoneyFlowTile(
                    masuk: false,
                    label: 'Uang Keluar',
                    keterangan: 'Kembalian',
                    amount: kembalian,
                    amountSize: 28,
                    labelSize: 15.5,
                  ),
              ],
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: bisaBayar ? () => _bayarSekarang(cart, dipilih) : null,
              icon: _saving
                  ? SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: scheme.primary,
                      ),
                    )
                  : const Icon(Icons.check_circle_outline_rounded, size: 25),
              label: Text(_saving ? 'Menyimpan...' : 'Bayar & Simpan'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(62),
                textStyle: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}

class _CartLine extends StatelessWidget {
  final CartItem item;
  final bool diceklis;
  final VoidCallback? onToggle;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  const _CartLine({
    super.key,
    required this.item,
    required this.diceklis,
    required this.onToggle,
    required this.onMinus,
    required this.onPlus,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final nama = item.product.nama;
    final warnaTeks = diceklis ? scheme.onSurface : scheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        padding: const EdgeInsets.fromLTRB(8, 8, 12, 10),
        decoration: BoxDecoration(
          color: diceklis
              ? scheme.primaryContainer.withValues(alpha: 0.34)
              : scheme.surfaceContainerHighest.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: diceklis
                ? scheme.primary.withValues(alpha: 0.45)
                : scheme.outlineVariant.withValues(alpha: 0.7),
            width: 1.4,
          ),
        ),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  button: true,
                  checked: diceklis,
                  label: 'Ceklis $nama',
                  child: InkWell(
                    onTap: onToggle,
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: Icon(
                        diceklis
                            ? Icons.check_box_rounded
                            : Icons.check_box_outline_blank_rounded,
                        size: 32,
                        color: diceklis
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nama,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                            color: warnaTeks,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${rupiah(item.product.hargaJual)} × ${item.qty} = ${rupiah(item.subtotal)}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        if (!diceklis) ...[
                          const SizedBox(height: 3),
                          Text(
                            'Tidak dihitung',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 52),
              child: Row(
                children: [
                  Text(
                    'Jumlah',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  _StepButton(
                    icon: Icons.remove_rounded,
                    onPressed: onMinus,
                    filled: false,
                  ),
                  SizedBox(
                    width: 42,
                    child: Text(
                      '${item.qty}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: warnaTeks,
                      ),
                    ),
                  ),
                  _StepButton(
                    icon: Icons.add_rounded,
                    onPressed: onPlus,
                    filled: true,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;
  final bool filled;

  const _StepButton({
    required this.icon,
    required this.onPressed,
    required this.filled,
  });

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    const size = Size(46, 46);

    return SizedBox(
      width: 46,
      height: 46,
      child: filled
          ? FilledButton(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                minimumSize: size,
                padding: EdgeInsets.zero,
                shape: shape,
              ),
              child: Icon(icon, size: 26),
            )
          : OutlinedButton(
              onPressed: onPressed,
              style: OutlinedButton.styleFrom(
                minimumSize: size,
                padding: EdgeInsets.zero,
                shape: shape,
              ),
              child: Icon(icon, size: 26),
            ),
    );
  }
}

class _MoneyChip extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const _MoneyChip({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ActionChip(
      label: Text(label),
      onPressed: onPressed,
      backgroundColor: scheme.primaryContainer.withValues(alpha: 0.55),
      labelStyle: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: scheme.onPrimaryContainer,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.primary.withValues(alpha: 0.22)),
      ),
    );
  }
}
