import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../database/db_helper.dart';
import '../models/app_transaction.dart';
import '../utils/format.dart';
import '../utils/report_exporter.dart';
import '../widgets/stat_card.dart';

enum _Periode { hariIni, tujuhHari, tigaPuluhHari }

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  _Periode _periode = _Periode.hariIni;
  ReportSummary? _summary;
  List<TopProduct> _top = [];
  FormatLaporan? _exporting;

  @override
  void initState() {
    super.initState();
    _load();
  }

  ({DateTime from, DateTime to, String label}) _rentang() {
    final now = DateTime.now();
    final hariIni = DateTime(now.year, now.month, now.day);
    final to = hariIni.add(const Duration(days: 1));
    final from = switch (_periode) {
      _Periode.hariIni => hariIni,
      _Periode.tujuhHari => hariIni.subtract(const Duration(days: 6)),
      _Periode.tigaPuluhHari => hariIni.subtract(const Duration(days: 29)),
    };
    final label = switch (_periode) {
      _Periode.hariIni => 'Hari ini, ${tanggalLengkap(hariIni)}',
      _Periode.tujuhHari =>
        '7 hari terakhir, ${tanggalLengkap(from)} s.d. ${tanggalLengkap(hariIni)}',
      _Periode.tigaPuluhHari =>
        '30 hari terakhir, ${tanggalLengkap(from)} s.d. ${tanggalLengkap(hariIni)}',
    };
    return (from: from, to: to, label: label);
  }

  Future<void> _load() async {
    final r = _rentang();
    final s = await DbHelper.instance.getSummary(r.from, r.to);
    final t = await DbHelper.instance.getTopProducts(r.from, r.to);
    if (mounted) {
      setState(() {
        _summary = s;
        _top = t;
      });
    }
  }

  String _keteranganTersimpan(FormatLaporan format) => switch (format) {
        FormatLaporan.pdf =>
          'File PDF berhasil disimpan. Buka lewat aplikasi File atau '
              'pembaca PDF.',
        FormatLaporan.excel =>
          'File Excel berhasil disimpan. Buka lewat aplikasi File, '
              'Excel, atau Google Sheets.',
        FormatLaporan.csv =>
          'File CSV berhasil disimpan. Buka lewat aplikasi File, '
              'Excel, atau Google Sheets.',
      };

  Future<void> _unduhLaporan(FormatLaporan format) async {
    if (_exporting != null) return;
    setState(() => _exporting = format);
    try {
      final r = _rentang();
      final nama = await ReportExporter.simpan(
        from: r.from,
        to: r.to,
        periodeLabel: r.label,
        format: format,
      );
      if (!mounted) return;
      if (nama == null) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(content: Text('Unduhan laporan dibatalkan.')),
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
              'Laporan Tersimpan',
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
                  _keteranganTersimpan(format),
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
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Gagal menyimpan laporan: '
              '${e.message ?? 'kesalahan tidak diketahui'}.',
            ),
          ),
        );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(content: Text('Gagal membuat laporan. Coba lagi.')),
        );
    } finally {
      if (mounted) setState(() => _exporting = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final profitColor = isDark ? Colors.orange.shade300 : Colors.orange.shade800;
    final trxColor = isDark ? Colors.blue.shade300 : Colors.blue.shade700;
    final s = _summary;
    final maxQty = _top.isEmpty ? 1 : _top.first.qty;

    return Scaffold(
      appBar: AppBar(title: const Text('Laporan Penjualan')),
      body: s == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                children: [
                  SegmentedButton<_Periode>(
                    showSelectedIcon: false,
                    style: const ButtonStyle(
                      minimumSize: WidgetStatePropertyAll(Size(0, 52)),
                      textStyle: WidgetStatePropertyAll(
                        TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    segments: const [
                      ButtonSegment(
                        value: _Periode.hariIni,
                        label: Text('Hari ini'),
                      ),
                      ButtonSegment(
                        value: _Periode.tujuhHari,
                        label: Text('7 Hari'),
                      ),
                      ButtonSegment(
                        value: _Periode.tigaPuluhHari,
                        label: Text('30 Hari'),
                      ),
                    ],
                    selected: {_periode},
                    onSelectionChanged: (v) {
                      setState(() => _periode = v.first);
                      _load();
                    },
                  ),
                  const SizedBox(height: 12),
                  _FormatDownloadButton(
                    format: FormatLaporan.pdf,
                    icon: Icons.picture_as_pdf_rounded,
                    exporting: _exporting == FormatLaporan.pdf,
                    onPressed: _exporting == null
                        ? () => _unduhLaporan(FormatLaporan.pdf)
                        : null,
                  ),
                  const SizedBox(height: 8),
                  _FormatDownloadButton(
                    format: FormatLaporan.excel,
                    icon: Icons.table_view_rounded,
                    exporting: _exporting == FormatLaporan.excel,
                    onPressed: _exporting == null
                        ? () => _unduhLaporan(FormatLaporan.excel)
                        : null,
                  ),
                  const SizedBox(height: 8),
                  _FormatDownloadButton(
                    format: FormatLaporan.csv,
                    icon: Icons.description_outlined,
                    exporting: _exporting == FormatLaporan.csv,
                    onPressed: _exporting == null
                        ? () => _unduhLaporan(FormatLaporan.csv)
                        : null,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: StatCard(
                          label: 'Omzet',
                          value: rupiah(s.omzet),
                          icon: Icons.payments_outlined,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: StatCard(
                          label: 'Laba kotor',
                          value: rupiah(s.laba),
                          icon: Icons.trending_up_rounded,
                          color: profitColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  StatCard(
                    label: 'Jumlah transaksi',
                    value: '${s.jumlahTransaksi}',
                    icon: Icons.receipt_long_outlined,
                    color: trxColor,
                  ),
                  const SizedBox(height: 26),
                  Row(
                    children: [
                      Icon(
                        Icons.leaderboard_rounded,
                        color: scheme.primary,
                        size: 25,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Produk terlaris',
                        style: theme.textTheme.titleMedium,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_top.isEmpty)
                    _EmptyTopProducts(periode: _periode)
                  else
                    ..._top.asMap().entries.map((e) {
                      final p = e.value;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _TopProductCard(
                          rank: e.key + 1,
                          product: p,
                          progress: p.qty / maxQty,
                        ),
                      );
                    }),
                ],
              ),
            ),
    );
  }
}

class _FormatDownloadButton extends StatelessWidget {
  final FormatLaporan format;
  final IconData icon;
  final bool exporting;
  final VoidCallback? onPressed;

  const _FormatDownloadButton({
    required this.format,
    required this.icon,
    required this.exporting,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return FilledButton.tonalIcon(
      onPressed: onPressed,
      icon: exporting
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            )
          : Icon(icon, size: 27),
      label: Text(
        exporting
            ? 'Menyiapkan ${format.label}...'
            : 'Unduh Laporan ${format.label}',
      ),
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        textStyle: const TextStyle(
          fontSize: 16.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _TopProductCard extends StatelessWidget {
  final int rank;
  final TopProduct product;
  final double progress;

  const _TopProductCard({
    required this.rank,
    required this.product,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final highlight = rank <= 3;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: highlight
                        ? scheme.primary
                        : scheme.surfaceContainerHighest,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$rank',
                    style: TextStyle(
                      color: highlight
                          ? scheme.onPrimary
                          : scheme.onSurfaceVariant,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    product.nama,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${product.qty} terjual',
                    style: TextStyle(
                      color: scheme.onPrimaryContainer,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress.clamp(0.0, 1.0).toDouble(),
                minHeight: 10,
                backgroundColor: scheme.surfaceContainerHighest,
                color: scheme.primary,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              rupiah(product.pendapatan),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyTopProducts extends StatelessWidget {
  final _Periode periode;

  const _EmptyTopProducts({required this.periode});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final label = switch (periode) {
      _Periode.hariIni => 'hari ini',
      _Periode.tujuhHari => '7 hari terakhir',
      _Periode.tigaPuluhHari => '30 hari terakhir',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        child: Column(
          children: [
            Icon(
              Icons.bar_chart_rounded,
              size: 52,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.55),
            ),
            const SizedBox(height: 10),
            Text(
              'Belum ada penjualan pada periode ini.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Coba pilih periode lain, atau catat transaksi $label di kasir.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
