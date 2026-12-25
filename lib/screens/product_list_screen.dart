import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../database/db_helper.dart';
import '../models/product.dart';
import '../providers/product_provider.dart';
import '../utils/format.dart';
import '../utils/product_importer.dart';
import '../widgets/category_icon_bar.dart';
import '../widgets/product_avatar.dart';
import 'product_form_screen.dart';

enum _ProdukAction { ubah, hapus }

class ProductListScreen extends StatefulWidget {
  const ProductListScreen({super.key});

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  final _searchCtrl = TextEditingController();
  bool _mengimpor = false;

  @override
  void initState() {
    super.initState();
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

  Future<void> _buka([Product? p]) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ProductFormScreen(product: p)),
    );
  }

  Future<void> _hapus(Product p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final scheme = Theme.of(ctx).colorScheme;
        return AlertDialog(
          icon: Icon(
            Icons.delete_outline_rounded,
            color: scheme.error,
            size: 34,
          ),
          title: const Text('Hapus produk?'),
          content: Text(
            '"${p.nama}" akan dihapus. Riwayat transaksi tidak ikut terhapus.',
          ),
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
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );
    if (ok == true && mounted) {
      await context.read<ProductProvider>().remove(p.id!);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"${p.nama}" sudah dihapus.')),
        );
      }
    }
  }

  Future<void> _importExcel() async {
    if (_mengimpor) return;
    final pp = context.read<ProductProvider>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _mengimpor = true);
    try {
      final file = await ProductImporter.pilihFileExcel();
      if (!mounted) return;
      if (file == null) return;

      final barcodes = await DbHelper.instance.getAllBarcodes();
      final hasil = ProductImporter.parseExcel(
        file.bytes,
        barcodeTerpakai: barcodes,
      );
      if (!mounted) return;

      if (hasil.adaKesalahan) {
        await _dialogKesalahanImport(file.nama, hasil.kesalahan);
        return;
      }

      final yakin = await _dialogKonfirmasiImport(
        file.nama,
        hasil.produk.length,
      );
      if (yakin != true || !mounted) return;

      await DbHelper.instance.insertProducts(hasil.produk);
      _searchCtrl.clear();
      await pp.resetFilter();
      if (!mounted) return;
      await _dialogSuksesImport(file.nama, hasil.produk.length);
    } on PlatformException catch (e) {
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Gagal membaca file: ${e.message ?? 'kesalahan tidak diketahui'}.',
            ),
          ),
        );
    } catch (_) {
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Gagal mengimpor data. Periksa kembali isi file Excel.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _mengimpor = false);
    }
  }

  Future<void> _unduhTemplate() async {
    if (_mengimpor) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _mengimpor = true);
    try {
      final nama = await ProductImporter.simpanTemplate();
      if (!mounted) return;
      if (nama == null) {
        messenger
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(content: Text('Unduhan template dibatalkan.')),
          );
        return;
      }
      await showDialog<void>(
        context: context,
        builder: (ctx) {
          final scheme = Theme.of(ctx).colorScheme;
          return AlertDialog(
            icon: Container(
              width: 66,
              height: 66,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.download_done_rounded,
                color: scheme.onPrimaryContainer,
                size: 38,
              ),
            ),
            title: const Text(
              'Template Tersimpan',
              textAlign: TextAlign.center,
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  nama,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Isi file Excel tersebut dengan data barang, simpan, lalu '
                  'pilih tombol Import dari Excel.',
                  textAlign: TextAlign.center,
                  style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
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
    } on PlatformException catch (e) {
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Gagal menyimpan template: '
              '${e.message ?? 'kesalahan tidak diketahui'}.',
            ),
          ),
        );
    } catch (_) {
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(content: Text('Gagal membuat template. Coba lagi.')),
        );
    } finally {
      if (mounted) setState(() => _mengimpor = false);
    }
  }

  Future<void> _dialogKesalahanImport(String namaFile, List<String> pesan) {
    return showDialog<void>(
      context: context,
      builder: (ctx) {
        final scheme = Theme.of(ctx).colorScheme;
        return AlertDialog(
          scrollable: true,
          icon: Icon(
            Icons.error_outline_rounded,
            color: scheme.error,
            size: 38,
          ),
          title: const Text('Import Gagal', textAlign: TextAlign.center),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'File "$namaFile" belum bisa diimpor. Perbaiki kesalahan '
                'berikut lalu coba lagi:',
                style: Theme.of(ctx).textTheme.bodyMedium,
              ),
              const SizedBox(height: 10),
              for (final p in pesan)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '- $p',
                    style: TextStyle(
                      fontSize: 14,
                      color: scheme.error,
                    ),
                  ),
                ),
            ],
          ),
          actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 18),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              child: const Text('Mengerti'),
            ),
          ],
        );
      },
    );
  }

  Future<bool?> _dialogKonfirmasiImport(String namaFile, int jumlah) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) {
        final scheme = Theme.of(ctx).colorScheme;
        return AlertDialog(
          icon: Container(
            width: 66,
            height: 66,
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.upload_file_rounded,
              color: scheme.onPrimaryContainer,
              size: 36,
            ),
          ),
          title: const Text('Import Produk?', textAlign: TextAlign.center),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                namaFile,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '$jumlah produk akan ditambahkan ke daftar Produk & Stok.',
                textAlign: TextAlign.center,
                style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
          actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              style: TextButton.styleFrom(
                minimumSize: const Size(96, 56),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(
                minimumSize: const Size(150, 56),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: Text('Import $jumlah Produk'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _dialogSuksesImport(String namaFile, int jumlah) {
    return showDialog<void>(
      context: context,
      builder: (ctx) {
        final scheme = Theme.of(ctx).colorScheme;
        return AlertDialog(
          icon: Container(
            width: 66,
            height: 66,
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.check_rounded,
              color: scheme.onPrimaryContainer,
              size: 40,
            ),
          ),
          title: const Text('Import Berhasil', textAlign: TextAlign.center),
          content: Text(
            '$jumlah produk dari file "$namaFile" berhasil ditambahkan.',
            textAlign: TextAlign.center,
            style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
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
  }

  @override
  Widget build(BuildContext context) {
    final pp = context.watch<ProductProvider>();
    final hasFilter = pp.query.trim().isNotEmpty || pp.kategori != null;

    return Scaffold(
      appBar: AppBar(title: const Text('Produk & Stok')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _buka(),
        icon: const Icon(Icons.add_rounded, size: 28),
        label: const Text('Tambah Produk'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: TextField(
              controller: _searchCtrl,
              style: const TextStyle(fontSize: 17),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Cari produk...',
                prefixIcon: const Icon(Icons.search_rounded, size: 27),
                suffixIcon: _searchCtrl.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Hapus pencarian',
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _searchCtrl.clear();
                          pp.setQuery('');
                        },
                      ),
              ),
              onChanged: (v) {
                setState(() {});
                pp.setQuery(v);
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: _mengimpor ? null : _importExcel,
                    icon: _mengimpor
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : const Icon(Icons.upload_file_rounded, size: 24),
                    label: Text(
                      _mengimpor ? 'Memproses...' : 'Import dari Excel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Tooltip(
                  message: 'Unduh template Excel untuk import',
                  child: OutlinedButton.icon(
                    onPressed: _mengimpor ? null : _unduhTemplate,
                    icon: const Icon(Icons.download_rounded, size: 22),
                    label: const Text('Template'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 50),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          CategoryIconBar(
            selected: pp.kategori,
            onSelected: pp.setKategori,
          ),
          Expanded(
            child: pp.items.isEmpty
                ? _EmptyProducts(
                    hasFilter: hasFilter,
                    onAdd: () => _buka(),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
                    itemCount: pp.items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final p = pp.items[i];
                      return _ProductCard(
                        product: p,
                        onTap: () => _buka(p),
                        onLongPress: () => _hapus(p),
                        onAction: (action) {
                          if (action == _ProdukAction.ubah) {
                            _buka(p);
                          } else {
                            _hapus(p);
                          }
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  final Product product;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final ValueChanged<_ProdukAction> onAction;

  const _ProductCard({
    required this.product,
    required this.onTap,
    required this.onLongPress,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
          child: Row(
            children: [
              ProductAvatar(kategori: product.kategori, size: 50),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.nama,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${product.kategori} • Jual ${rupiah(product.hargaJual)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _StockBadge(product: product),
                        Text(
                          'Beli ${rupiah(product.hargaBeli)}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              PopupMenuButton<_ProdukAction>(
                tooltip: 'Menu ${product.nama}',
                icon: const Icon(Icons.more_vert_rounded),
                iconSize: 26,
                onSelected: onAction,
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: _ProdukAction.ubah,
                    height: 54,
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined, size: 23),
                        SizedBox(width: 12),
                        Text('Ubah produk', style: TextStyle(fontSize: 16)),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: _ProdukAction.hapus,
                    height: 54,
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline_rounded, size: 23),
                        SizedBox(width: 12),
                        Text('Hapus produk', style: TextStyle(fontSize: 16)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StockBadge extends StatelessWidget {
  final Product product;

  const _StockBadge({required this.product});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final warning = product.stokMenipis;
    final color = warning ? scheme.error : scheme.primary;
    final text = product.habis
        ? 'Habis'
        : '${product.stok} ${product.satuan}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (warning) ...[
            Icon(Icons.warning_amber_rounded, size: 14, color: color),
            const SizedBox(width: 3),
          ],
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyProducts extends StatelessWidget {
  final bool hasFilter;
  final VoidCallback onAdd;

  const _EmptyProducts({required this.hasFilter, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hasFilter
                  ? Icons.search_off_rounded
                  : Icons.inventory_2_outlined,
              size: 72,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.55),
            ),
            const SizedBox(height: 14),
            Text(
              hasFilter ? 'Produk tidak ditemukan' : 'Belum ada produk',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              hasFilter
                  ? 'Coba kata kunci atau kategori lain.'
                  : 'Tambahkan barang dagangan pertama Anda.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (!hasFilter) ...[
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add_rounded, size: 26),
                label: const Text('Tambah Produk'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(220, 58),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
