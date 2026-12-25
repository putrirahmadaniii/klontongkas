import 'package:flutter/material.dart';

import '../utils/format.dart';

/// Warna untuk uang masuk (pembayaran dari pembeli): hijau.
Color warnaUangMasuk(ThemeData theme) =>
    theme.brightness == Brightness.dark ? Colors.green.shade300 : Colors.green.shade700;

/// Warna untuk uang keluar (kembalian ke pembeli): oranye.
Color warnaUangKeluar(ThemeData theme) =>
    theme.brightness == Brightness.dark ? Colors.orange.shade300 : Colors.orange.shade800;

/// Kotak berwarna untuk membedakan uang masuk (hijau) dan uang keluar
/// (oranye) dengan nominal yang besar dan jelas. Dipakai di popup transaksi
/// berhasil, lembar pembayaran kasir, dan detail riwayat transaksi.
class MoneyFlowTile extends StatelessWidget {
  final bool masuk;
  final String label;
  final String? keterangan;
  final int amount;
  final double amountSize;
  final double labelSize;

  const MoneyFlowTile({
    super.key,
    required this.masuk,
    required this.label,
    this.keterangan,
    required this.amount,
    this.amountSize = 22,
    this.labelSize = 14.5,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final color = masuk ? warnaUangMasuk(theme) : warnaUangKeluar(theme);
    final icon = masuk ? Icons.south_west_rounded : Icons.north_east_rounded;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: dark ? 0.16 : 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: color.withValues(alpha: 0.45),
          width: 1.3,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 23),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  keterangan == null ? label : '$label ($keterangan)',
                  style: TextStyle(
                    fontSize: labelSize,
                    fontWeight: FontWeight.w800,
                    color: color,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 1),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    rupiah(amount),
                    style: TextStyle(
                      fontSize: amountSize,
                      fontWeight: FontWeight.w800,
                      color: color,
                      height: 1.15,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
