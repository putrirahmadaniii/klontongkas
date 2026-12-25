import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Hasil pemrosesan satu barcode.
class ScanResult {
  final String message;
  final bool ok;

  /// `true` untuk pesan netral (mis. pengguna membatalkan konfirmasi):
  /// tidak dianggap sukses maupun gagal.
  final bool neutral;

  const ScanResult(this.message, this.ok, {this.neutral = false});
}

typedef ScanHandler = Future<ScanResult> Function(String code);

/// Panel kamera pemindai barcode yang bisa ditanam langsung di layar.
///
/// - [continuous] `true` (kasir): kamera tetap memindai dan setiap barcode
///   diproses lewat [onCode]. Barang yang sama tidak dihitung berulang selama
///   masih terlihat di kamera.
/// - [continuous] `false` (form produk): setelah satu barcode berhasil
///   ([ScanResult.ok]) kamera berhenti dan panel menampilkan tombol
///   [repeatLabel] untuk memindai lagi.
/// - [autoStart] `false`: kamera belum dinyalakan sampai pengguna menekan
///   tombol mulai (dipakai di form ubah produk).
class BarcodeScannerPanel extends StatefulWidget {
  final ScanHandler onCode;
  final bool continuous;
  final bool autoStart;
  final double height;
  final String hint;
  final String repeatLabel;

  const BarcodeScannerPanel({
    super.key,
    required this.onCode,
    this.continuous = true,
    this.autoStart = true,
    this.height = 200,
    this.hint = 'Arahkan kamera ke barcode barang',
    this.repeatLabel = 'Scan Lagi',
  });

  @override
  State<BarcodeScannerPanel> createState() => BarcodeScannerPanelState();
}

class BarcodeScannerPanelState extends State<BarcodeScannerPanel>
    with WidgetsBindingObserver {
  late final MobileScannerController _controller;

  String? _lastCode;
  DateTime _lastTime = DateTime.fromMillisecondsSinceEpoch(0);
  bool _processing = false;
  bool _paused = false;
  bool _suspended = false;
  ScanResult? _result;

  @override
  void initState() {
    super.initState();
    _paused = !widget.autoStart;
    _controller = MobileScannerController(autoStart: widget.autoStart);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        if (_controller.value.isRunning) {
          _controller.stop();
        }
      case AppLifecycleState.resumed:
        // Jangan mulai ulang otomatis kalau kamera sedang dijeda pengguna
        // atau izin kamera belum diberikan (supaya dialog izin tidak
        // muncul berulang-ulang).
        if (!_paused &&
            !_suspended &&
            _controller.value.hasCameraPermission &&
            !_controller.value.isRunning) {
          _controller.start();
        }
    }
  }

  /// Hentikan kamera sementara, misalnya saat dialog konfirmasi atau lembar
  /// keranjang terbuka.
  Future<void> pauseScanning() async {
    _suspended = true;
    try {
      await _controller.stop();
    } catch (_) {
      // Abaikan; kamera memang belum berjalan.
    }
  }

  /// Lanjutkan kamera setelah [pauseScanning].
  Future<void> resumeScanning() async {
    _suspended = false;
    if (!mounted || _paused) return;
    if (_controller.value.hasCameraPermission &&
        !_controller.value.isRunning) {
      try {
        await _controller.start();
      } catch (_) {
        // Kegagalan ditampilkan lewat errorBuilder.
      }
    }
  }

  /// Mulai atau lanjutkan pemindaian dari luar panel, misalnya dari tombol
  /// "Scan Barcode dari Kemasan" di form produk.
  Future<void> startScanning() async {
    if (!mounted) return;
    setState(() {
      _paused = false;
      _suspended = false;
      _result = null;
    });
    _lastCode = null;
    try {
      await _controller.start();
    } catch (_) {
      // Kegagalan kamera ditampilkan lewat errorBuilder MobileScanner.
    }
  }

  Future<void> _retry() async {
    try {
      await _controller.start();
    } catch (_) {
      // Biarkan errorBuilder menampilkan pesan.
    }
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_processing || _paused || _suspended) return;

    String? code;
    for (final b in capture.barcodes) {
      final v = b.rawValue;
      if (v != null && v.isNotEmpty) {
        code = v;
        break;
      }
    }
    if (code == null) return;

    // Barcode yang sama diabaikan selama masih terlihat di kamera supaya
    // satu barang tidak terhitung berulang. Setelah hilang sekitar 1,5 detik,
    // barcode yang sama boleh dipindai lagi.
    final now = DateTime.now();
    if (code == _lastCode &&
        now.difference(_lastTime) < const Duration(milliseconds: 1500)) {
      _lastTime = now;
      return;
    }
    _lastCode = code;
    _lastTime = now;

    HapticFeedback.mediumImpact();

    _processing = true;
    ScanResult result;
    try {
      result = await widget.onCode(code);
    } catch (_) {
      result = const ScanResult('Gagal memproses barcode. Coba lagi.', false);
    }
    // Segarkan waktu deteksi supaya barcode yang masih berada di depan kamera
    // tidak langsung memicu dialog/pemrosesan lagi setelah konfirmasi ditutup.
    _lastTime = DateTime.now();
    _processing = false;
    if (!mounted) return;

    final berhenti = !widget.continuous && result.ok;
    setState(() {
      _result = result;
      if (berhenti) _paused = true;
    });
    if (berhenti) {
      await _controller.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Color(0xFF101410)),
            MobileScanner(
              controller: _controller,
              fit: BoxFit.cover,
              onDetect: _onDetect,
              placeholderBuilder: (context, child) =>
                  const ColoredBox(color: Color(0xFF101410)),
              errorBuilder: (context, error, child) => _CameraErrorView(
                error: error,
                onRetry: _retry,
              ),
            ),
            Positioned.fill(
              child: ValueListenableBuilder<MobileScannerState>(
                valueListenable: _controller,
                builder: (context, state, _) {
                  if (_paused) {
                    return _PausedView(
                      result: _result,
                      idle: !widget.autoStart && _result == null,
                      isDark: isDark,
                      repeatLabel: widget.repeatLabel,
                      onStart: startScanning,
                    );
                  }
                  if (state.error != null) {
                    // Pesan error dan tombol coba lagi ada di errorBuilder.
                    return const SizedBox.shrink();
                  }
                  if (!state.isInitialized) {
                    return const _LoadingView();
                  }
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      Positioned(
                        top: 56,
                        left: 26,
                        right: 26,
                        bottom: 58,
                        child: const IgnorePointer(child: _ScanFrame()),
                      ),
                      Positioned(
                        top: 6,
                        right: 8,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _RoundToolButton(
                              tooltip: state.torchState == TorchState.on
                                  ? 'Matikan senter'
                                  : 'Nyalakan senter',
                              icon: state.torchState == TorchState.on
                                  ? Icons.flashlight_on_rounded
                                  : Icons.flashlight_off_rounded,
                              highlighted: state.torchState == TorchState.on,
                              onPressed: () => _controller.toggleTorch(),
                            ),
                            const SizedBox(width: 6),
                            _RoundToolButton(
                              tooltip: 'Ganti kamera',
                              icon: Icons.cameraswitch_rounded,
                              onPressed: () => _controller.switchCamera(),
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        left: 8,
                        right: 8,
                        bottom: 8,
                        child: IgnorePointer(
                          child: _ResultBanner(
                            result: _result,
                            hint: widget.hint,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF101410).withValues(alpha: 0.72),
      child: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Colors.white70,
              ),
            ),
            SizedBox(height: 10),
            Text(
              'Menyiapkan kamera...',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraErrorView extends StatelessWidget {
  final MobileScannerException error;
  final VoidCallback onRetry;

  const _CameraErrorView({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final denied =
        error.errorCode == MobileScannerErrorCode.permissionDenied;
    final message = denied
        ? 'Izin kamera belum diberikan.\nTekan "Coba Lagi", lalu pilih Izinkan.'
        : 'Kamera tidak bisa dibuka.';

    return ColoredBox(
      color: const Color(0xFF1A1D1A),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                denied
                    ? Icons.no_photography_outlined
                    : Icons.videocam_off_outlined,
                color: Colors.white70,
                size: 30,
              ),
              const SizedBox(height: 4),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 21),
                label: const Text('Coba Lagi'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(170, 44),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  textStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                  backgroundColor: Colors.white24,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PausedView extends StatelessWidget {
  final ScanResult? result;
  final bool idle;
  final bool isDark;
  final String repeatLabel;
  final VoidCallback onStart;

  const _PausedView({
    required this.result,
    required this.idle,
    required this.isDark,
    required this.repeatLabel,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final okColor = isDark ? Colors.green.shade300 : Colors.green.shade700;
    final textColor = idle
        ? scheme.onSurface
        : (isDark ? Colors.green.shade200 : Colors.green.shade900);
    final background = idle
        ? (isDark ? const Color(0xFF1B211B) : const Color(0xFFEAF1E8))
        : (isDark ? const Color(0xFF14301B) : const Color(0xFFE6F4E8));
    final accent = idle ? scheme.primary : okColor;
    final onAccent = idle ? scheme.onPrimary : (isDark ? Colors.black : Colors.white);
    final message = idle
        ? 'Scan barcode dari kemasan barang'
        : (result?.message ?? 'Barcode terbaca');

    return ColoredBox(
      color: background,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              idle ? Icons.qr_code_scanner_rounded : Icons.check_circle_rounded,
              size: 32,
              color: idle ? scheme.primary : okColor,
            ),
            const SizedBox(height: 4),
            Text(
              message,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: textColor,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: onStart,
              icon: const Icon(Icons.qr_code_scanner_rounded, size: 22),
              label: Text(idle ? 'Mulai Scan' : repeatLabel),
              style: FilledButton.styleFrom(
                minimumSize: const Size(190, 46),
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                textStyle: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                ),
                backgroundColor: accent,
                foregroundColor: onAccent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundToolButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final bool highlighted;

  const _RoundToolButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: highlighted
              ? const Color(0xFFF9A825)
              : Colors.black.withValues(alpha: 0.55),
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: SizedBox(
              width: 46,
              height: 46,
              child: Icon(
                icon,
                size: 24,
                color: highlighted ? Colors.black : Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScanFrame extends StatelessWidget {
  const _ScanFrame();

  Widget _corner({required bool top, required bool left}) {
    const len = 32.0;
    const side = BorderSide(color: Color(0xFF69F0AE), width: 4);

    return Positioned(
      top: top ? 0 : null,
      bottom: top ? null : 0,
      left: left ? 0 : null,
      right: left ? null : 0,
      child: Container(
        width: len,
        height: len,
        decoration: BoxDecoration(
          border: Border(
            top: top ? side : BorderSide.none,
            bottom: top ? BorderSide.none : side,
            left: left ? side : BorderSide.none,
            right: left ? BorderSide.none : side,
          ),
          borderRadius: BorderRadius.only(
            topLeft: top && left ? const Radius.circular(14) : Radius.zero,
            topRight: top && !left ? const Radius.circular(14) : Radius.zero,
            bottomLeft: !top && left ? const Radius.circular(14) : Radius.zero,
            bottomRight: !top && !left ? const Radius.circular(14) : Radius.zero,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.35),
                width: 1.5,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
          ),
        ),
        _corner(top: true, left: true),
        _corner(top: true, left: false),
        _corner(top: false, left: true),
        _corner(top: false, left: false),
      ],
    );
  }
}

class _ResultBanner extends StatelessWidget {
  final ScanResult? result;
  final String hint;

  const _ResultBanner({required this.result, required this.hint});

  @override
  Widget build(BuildContext context) {
    final r = result;
    final neutral = r?.neutral ?? false;
    final background = r == null
        ? Colors.black.withValues(alpha: 0.62)
        : neutral
            ? const Color(0xFF37474F)
            : (r.ok ? const Color(0xFF1B5E20) : const Color(0xFFB71C1C));
    final icon = r == null
        ? Icons.qr_code_scanner_rounded
        : neutral
            ? Icons.info_outline_rounded
            : (r.ok ? Icons.check_circle_rounded : Icons.error_rounded);
    final foreground = r == null ? Colors.white70 : Colors.white;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: foreground, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              r?.message ?? hint,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: foreground,
                fontSize: r == null ? 13.5 : 14,
                fontWeight: r == null ? FontWeight.w600 : FontWeight.w700,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
