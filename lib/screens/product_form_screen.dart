import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../providers/product_provider.dart';
import '../utils/format.dart';
import '../widgets/barcode_scanner_panel.dart';
import '../widgets/product_avatar.dart';

class ProductFormScreen extends StatefulWidget {
  final Product? product;

  const ProductFormScreen({super.key, this.product});

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _scrollCtrl = ScrollController();
  final _scannerKey = GlobalKey<BarcodeScannerPanelState>();
  late final TextEditingController _nama;
  late final TextEditingController _satuan;
  late final TextEditingController _hargaBeli;
  late final TextEditingController _hargaJual;
  late final TextEditingController _stok;
  late final TextEditingController _stokMin;
  late final TextEditingController _barcode;
  late String _kategori;

  bool get _edit => widget.product != null;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _nama = TextEditingController(text: p?.nama ?? '');
    _satuan = TextEditingController(text: p?.satuan ?? 'pcs');
    _hargaBeli = TextEditingController(text: p?.hargaBeli.toString() ?? '');
    _hargaJual = TextEditingController(text: p?.hargaJual.toString() ?? '');
    _stok = TextEditingController(text: p?.stok.toString() ?? '');
    _stokMin = TextEditingController(text: p?.stokMinimum.toString() ?? '5');
    _barcode = TextEditingController(text: p?.barcode ?? '');
    _kategori = p?.kategori ?? kategoriProduk.first;
  }

  @override
  void dispose() {
    for (final c in [
      _nama,
      _satuan,
      _hargaBeli,
      _hargaJual,
      _stok,
      _stokMin,
      _barcode,
    ]) {
      c.dispose();
    }
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<ScanResult> _onScan(String code) async {
    final pp = context.read<ProductProvider>();
    final sama = await pp.findByBarcode(code);
    if (!mounted) return const ScanResult('Dibatalkan.', false, neutral: true);
    if (sama != null && sama.id != widget.product?.id) {
      return ScanResult('Barcode sudah dipakai "${sama.nama}".', false);
    }

    // Hentikan kamera sementara selama pengguna memastikan barcode benar.
    await _scannerKey.currentState?.pauseScanning();
    if (!mounted) return const ScanResult('Dibatalkan.', false, neutral: true);

    final pakai = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _BarcodeConfirmDialog(
        code: code,
        namaBarang: _nama.text.trim(),
      ),
    );
    if (!mounted) return const ScanResult('Dibatalkan.', false, neutral: true);

    if (pakai == true) {
      _barcode.text = code;
      return ScanResult('Barcode $code siap dipakai.', true);
    }
    await _scannerKey.currentState?.resumeScanning();
    return const ScanResult(
      'Scan dibatalkan. Arahkan ke barcode yang benar.',
      false,
      neutral: true,
    );
  }

  /// Dipanggil dari tombol di dekat kolom barcode: gulir ke atas lalu
  /// nyalakan kamera lagi.
  Future<void> _scanUlangi() async {
    FocusScope.of(context).unfocus();
    if (_scrollCtrl.hasClients) {
      await _scrollCtrl.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
    if (!mounted) return;
    await _scannerKey.currentState?.startScanning();
  }

  String? _wajib(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null;

  String? _angka(String? v) {
    if (v == null || v.trim().isEmpty) return 'Wajib diisi';
    if (int.tryParse(v) == null) return 'Harus berupa angka';
    return null;
  }

  Future<void> _simpan() async {
    if (!_formKey.currentState!.validate()) return;

    final beli = int.parse(_hargaBeli.text);
    final jual = int.parse(_hargaJual.text);

    final kode = _barcode.text.trim();
    if (kode.isNotEmpty) {
      final sama = await context.read<ProductProvider>().findByBarcode(kode);
      if (!mounted) return;
      if (sama != null && sama.id != widget.product?.id) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Barcode sudah dipakai oleh "${sama.nama}".'),
          ),
        );
        return;
      }
    }

    if (jual < beli) {
      final lanjut = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Harga jual lebih rendah'),
          content: const Text(
            'Harga jual di bawah harga beli, berarti rugi. Tetap simpan?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Periksa lagi'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Tetap simpan'),
            ),
          ],
        ),
      );
      if (lanjut != true) return;
    }

    final p = Product(
      id: widget.product?.id,
      nama: _nama.text.trim(),
      kategori: _kategori,
      barcode: kode.isEmpty ? null : kode,
      satuan: _satuan.text.trim().isEmpty ? 'pcs' : _satuan.text.trim(),
      hargaBeli: beli,
      hargaJual: jual,
      stok: int.parse(_stok.text),
      stokMinimum: int.parse(_stokMin.text),
    );

    if (!mounted) return;
    final provider = context.read<ProductProvider>();
    if (_edit) {
      await provider.update(p);
    } else {
      await provider.add(p);
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final digits = [FilteringTextInputFormatter.digitsOnly];
    final scanHeight =
        (MediaQuery.sizeOf(context).height * 0.38).clamp(250.0, 320.0).toDouble();

    return Scaffold(
      appBar: AppBar(
        title: Text(_edit ? 'Ubah Produk' : 'Tambah Produk'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          controller: _scrollCtrl,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            BarcodeScannerPanel(
              key: _scannerKey,
              height: scanHeight,
              autoStart: !_edit,
              continuous: false,
              repeatLabel: 'Scan Lagi',
              onCode: _onScan,
            ),
            const SizedBox(height: 16),
            _SectionLabel(
              icon: Icons.info_outline_rounded,
              text: 'Informasi barang',
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _nama,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Nama produk',
                hintText: 'Contoh: Beras Premium',
                prefixIcon: Icon(Icons.shopping_bag_outlined),
              ),
              validator: _wajib,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _barcode,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Barcode (opsional)',
                helperText: 'Ketik manual atau scan lewat kamera di atas',
                prefixIcon: const Icon(Icons.qr_code_2_rounded, size: 26),
                suffixIcon: IconButton(
                  tooltip: 'Scan barcode',
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 27),
                  onPressed: _scanUlangi,
                ),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _scanUlangi,
              icon: const Icon(Icons.qr_code_scanner_rounded, size: 25),
              label: const Text('Scan Barcode dari Kemasan'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
              ),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _kategori,
              decoration: const InputDecoration(
                labelText: 'Kategori',
                prefixIcon: Icon(Icons.category_outlined),
              ),
              style: TextStyle(
                fontSize: 16.5,
                color: theme.colorScheme.onSurface,
              ),
              items: [
                for (final k in kategoriProduk)
                  DropdownMenuItem(
                    value: k,
                    child: Row(
                      children: [
                        ProductAvatar(kategori: k, size: 28),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(k, overflow: TextOverflow.ellipsis),
                        ),
                      ],
                    ),
                  ),
              ],
              onChanged: (v) => setState(() => _kategori = v ?? _kategori),
            ),
            const SizedBox(height: 26),
            _SectionLabel(
              icon: Icons.sell_outlined,
              text: 'Harga & stok',
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _hargaBeli,
                    keyboardType: TextInputType.number,
                    inputFormatters: digits,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Harga beli',
                      prefixText: 'Rp ',
                    ),
                    validator: _angka,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _hargaJual,
                    keyboardType: TextInputType.number,
                    inputFormatters: digits,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Harga jual',
                      prefixText: 'Rp ',
                    ),
                    validator: _angka,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _stok,
                    keyboardType: TextInputType.number,
                    inputFormatters: digits,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Stok',
                    ),
                    validator: _angka,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _satuan,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Satuan',
                      hintText: 'pcs, kg, botol',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _stokMin,
              keyboardType: TextInputType.number,
              inputFormatters: digits,
              decoration: const InputDecoration(
                labelText: 'Batas stok menipis',
                helperText:
                    'Peringatan merah muncul jika stok sama atau di bawah angka ini',
                prefixIcon: Icon(Icons.warning_amber_rounded),
              ),
              validator: _angka,
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: _simpan,
              icon: const Icon(Icons.save_outlined, size: 26),
              label: Text(_edit ? 'Simpan Perubahan' : 'Simpan Produk'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(64),
                textStyle: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BarcodeConfirmDialog extends StatelessWidget {
  final String code;
  final String namaBarang;

  const _BarcodeConfirmDialog({
    required this.code,
    required this.namaBarang,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return AlertDialog(
      icon: Container(
        width: 66,
        height: 66,
        decoration: BoxDecoration(
          color: scheme.primaryContainer,
          shape: BoxShape.circle,
        ),
        child: Icon(
          Icons.qr_code_scanner_rounded,
          color: scheme.onPrimaryContainer,
          size: 36,
        ),
      ),
      title: const Text(
        'Barcode terbaca',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (namaBarang.isNotEmpty) ...[
            Text(
              namaBarang,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 8),
          ],
          SelectableText(
            code,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Pastikan barcode ini sesuai kemasan barang.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          style: TextButton.styleFrom(
            minimumSize: const Size(104, 56),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          child: const Text('Scan Ulang'),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.pop(context, true),
          icon: const Icon(Icons.check_rounded, size: 24),
          label: const Text('Gunakan'),
          style: FilledButton.styleFrom(
            minimumSize: const Size(140, 56),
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

class _SectionLabel extends StatelessWidget {
  final IconData icon;
  final String text;

  const _SectionLabel({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 23, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Text(
          text,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
