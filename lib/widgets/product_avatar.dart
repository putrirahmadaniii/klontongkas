import 'package:flutter/material.dart';

/// Ikon dan warna kategori supaya daftar barang lebih mudah dikenali.
class ProductAvatar extends StatelessWidget {
  final String kategori;
  final double size;

  const ProductAvatar({
    super.key,
    required this.kategori,
    this.size = 50,
  });

  static IconData iconFor(String kategori) => switch (kategori) {
        'Sembako' => Icons.rice_bowl_outlined,
        'Minuman' => Icons.local_drink_outlined,
        'Makanan Ringan' => Icons.cookie_outlined,
        'Mie & Makanan Instan' => Icons.ramen_dining_outlined,
        'Rokok' => Icons.smoking_rooms_outlined,
        'Kebutuhan Rumah' => Icons.home_outlined,
        _ => Icons.shopping_bag_outlined,
      };

  static Color colorFor(String kategori, {bool dark = false}) {
    if (dark) {
      return switch (kategori) {
        'Sembako' => const Color(0xFF81C784),
        'Minuman' => const Color(0xFF64B5F6),
        'Makanan Ringan' => const Color(0xFFFFB74D),
        'Mie & Makanan Instan' => const Color(0xFFBCAAA4),
        'Rokok' => const Color(0xFFEF9A9A),
        'Kebutuhan Rumah' => const Color(0xFFCE93D8),
        _ => const Color(0xFF90A4AE),
      };
    }
    return switch (kategori) {
      'Sembako' => const Color(0xFF2E7D32),
      'Minuman' => const Color(0xFF1565C0),
      'Makanan Ringan' => const Color(0xFFE65100),
      'Mie & Makanan Instan' => const Color(0xFF8D6E63),
      'Rokok' => const Color(0xFFB71C1C),
      'Kebutuhan Rumah' => const Color(0xFF6A1B9A),
      _ => const Color(0xFF455A64),
    };
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = colorFor(kategori, dark: dark);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: dark ? 0.18 : 0.13),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(
        iconFor(kategori),
        color: color,
        size: size * 0.54,
      ),
    );
  }
}
