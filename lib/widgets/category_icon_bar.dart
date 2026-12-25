import 'package:flutter/material.dart';

import '../utils/format.dart';
import 'product_avatar.dart';

const double _lebarKartu = 108;
const double _jarakKartu = 10;

/// Deretan kartu kategori produk.
///
/// Setiap kategori tampil sebagai kartu berikon yang bisa diketuk untuk
/// memfilter daftar barang. Mengetuk kategori yang sedang aktif (atau
/// "Semua") akan menampilkan semua barang lagi. Kartu yang sedang terpilih
/// otomatis digulir ke tengah supaya tetap terlihat saat kategori diganti
/// dengan geseran daftar produk.
class CategoryIconBar extends StatefulWidget {
  final String? selected;
  final ValueChanged<String?> onSelected;
  final double height;
  final EdgeInsetsGeometry padding;

  const CategoryIconBar({
    super.key,
    required this.selected,
    required this.onSelected,
    this.height = 114,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
  });

  @override
  State<CategoryIconBar> createState() => _CategoryIconBarState();
}

class _CategoryIconBarState extends State<CategoryIconBar> {
  final ScrollController _ctrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _pastikanTerpilih(animate: false);
  }

  @override
  void didUpdateWidget(covariant CategoryIconBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      _pastikanTerpilih(animate: true);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _pastikanTerpilih({required bool animate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_ctrl.hasClients) return;
      final i = widget.selected == null
          ? 0
          : (kategoriProduk.indexOf(widget.selected!) + 1).clamp(0, kategoriProduk.length);
      final padding = widget.padding.resolve(Directionality.of(context));
      final pos = _ctrl.position;
      final kiri = padding.left + i * (_lebarKartu + _jarakKartu);
      final target = (kiri + _lebarKartu / 2 - pos.viewportDimension / 2)
          .clamp(0.0, pos.maxScrollExtent);
      if (animate) {
        _ctrl.animateTo(
          target,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        );
      } else {
        _ctrl.jumpTo(target);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    return SizedBox(
      height: widget.height,
      child: ListView.separated(
        controller: _ctrl,
        scrollDirection: Axis.horizontal,
        padding: widget.padding,
        itemCount: kategoriProduk.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: _jarakKartu),
        itemBuilder: (context, i) {
          if (i == 0) {
            return _CategoryCard(
              label: 'Semua',
              icon: Icons.grid_view_rounded,
              color: const Color(0xFF2E7D32),
              selected: selected == null,
              onTap: () => widget.onSelected(null),
            );
          }
          final k = kategoriProduk[i - 1];
          return _CategoryCard(
            label: k,
            icon: ProductAvatar.iconFor(k),
            color: ProductAvatar.colorFor(k),
            selected: selected == k,
            onTap: () => widget.onSelected(selected == k ? null : k),
          );
        },
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryCard({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;

    return Semantics(
      button: true,
      selected: selected,
      label: 'Kategori $label',
      child: SizedBox(
        width: _lebarKartu,
        child: Card(
          margin: EdgeInsets.zero,
          elevation: selected ? 4 : 1.5,
          shadowColor: color.withValues(alpha: selected ? 0.45 : 0.18),
          color: selected
              ? Color.alphaBlend(
                  color.withValues(alpha: dark ? 0.30 : 0.14),
                  scheme.surface,
                )
              : (dark ? scheme.surfaceContainerHigh : scheme.surface),
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(
              color: selected
                  ? color
                  : scheme.outlineVariant.withValues(alpha: 0.7),
              width: selected ? 2.5 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(icon, size: 26, color: Colors.white),
                      ),
                      if (selected)
                        Positioned(
                          top: -6,
                          right: -8,
                          child: Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: scheme.surface,
                                width: 2,
                              ),
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              size: 13,
                              color: Colors.white,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.15,
                      fontWeight:
                          selected ? FontWeight.w800 : FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
