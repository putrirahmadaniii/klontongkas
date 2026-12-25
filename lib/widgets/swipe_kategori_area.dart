import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Area daftar produk yang bisa digeser ke kiri/kanan untuk berpindah
/// kategori tanpa harus menekan kartu kategori di atas.
///
/// Geser ke kiri memanggil [onNext] (kategori berikutnya) dan geser ke kanan
/// memanggil [onPrev] (kategori sebelumnya). Geseran kecil akan kembali ke
/// posisi semula tanpa memanggil apa pun, sedangkan geseran cepat (flick)
/// tetap dikenali meskipun jaraknya pendek.
class SwipeKategoriArea extends StatefulWidget {
  final Widget child;
  final VoidCallback onNext;
  final VoidCallback onPrev;
  final double threshold;
  final double flickVelocity;
  final double maxDrag;

  const SwipeKategoriArea({
    super.key,
    required this.child,
    required this.onNext,
    required this.onPrev,
    this.threshold = 48,
    this.flickVelocity = 300,
    this.maxDrag = 90,
  });

  @override
  State<SwipeKategoriArea> createState() => _SwipeKategoriAreaState();
}

class _SwipeKategoriAreaState extends State<SwipeKategoriArea> {
  double _dx = 0;
  bool _menggeser = false;

  void _selesai(DragEndDetails details) {
    final dx = _dx;
    final kecepatan = details.primaryVelocity ?? 0;
    final int? arah;
    if (kecepatan <= -widget.flickVelocity) {
      arah = -1;
    } else if (kecepatan >= widget.flickVelocity) {
      arah = 1;
    } else if (dx <= -widget.threshold) {
      arah = -1;
    } else if (dx >= widget.threshold) {
      arah = 1;
    } else {
      arah = null;
    }

    setState(() {
      _dx = 0;
      _menggeser = false;
    });

    if (arah == null) return;
    HapticFeedback.selectionClick();
    if (arah < 0) {
      widget.onNext();
    } else {
      widget.onPrev();
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: (_) => setState(() {
        _menggeser = true;
        _dx = 0;
      }),
      onHorizontalDragUpdate: (details) {
        setState(() {
          _dx = (_dx + details.delta.dx).clamp(-widget.maxDrag, widget.maxDrag);
        });
      },
      onHorizontalDragEnd: _selesai,
      onHorizontalDragCancel: () => setState(() {
        _dx = 0;
        _menggeser = false;
      }),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: _dx),
        duration:
            _menggeser ? Duration.zero : const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        builder: (context, dx, child) =>
            Transform.translate(offset: Offset(dx, 0), child: child),
        child: widget.child,
      ),
    );
  }
}
