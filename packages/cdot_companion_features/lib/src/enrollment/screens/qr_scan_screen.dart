import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../models/enrollment_payload.dart';

/// Live camera screen that scans a QR code for device enrollment.
///
/// Opens the rear camera and fires [onScanned] once with the decoded text of
/// the first code that is actually an enrollment instruction. Anything else in
/// the frame is reported on screen and scanning continues, so a stray code
/// nearby does not drop the user out of the camera. Returns to the previous
/// screen via [onCancel].
class QrScanScreen extends StatefulWidget {
  const QrScanScreen({
    super.key,
    required this.onScanned,
    required this.onCancel,
  });

  /// Called once with the decoded QR payload as soon as a code is recognised.
  final ValueChanged<String> onScanned;

  /// Called when the user backs out without scanning.
  final VoidCallback onCancel;

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    facing: CameraFacing.back,
  );

  // Guards against the camera firing onDetect multiple times for the same code
  // before the navigation transition completes.
  bool _handled = false;

  // Set once a readable code turns out not to be an enrollment payload.
  bool _sawUnrelatedCode = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    final String? value = capture.barcodes
        .map((b) => b.rawValue)
        .firstWhere((v) => v != null && v.isNotEmpty, orElse: () => null);
    if (value == null) return;

    // Validate before leaving the camera: an enrollment QR can be a
    // provisioning bundle, a link or a bare token, and everything else is just
    // some other code that happened to be in shot.
    if (EnrollmentPayload.tryParse(value) == null) {
      if (!_sawUnrelatedCode && mounted) {
        setState(() => _sawUnrelatedCode = true);
      }
      return;
    }

    _handled = true;
    _controller.stop();
    widget.onScanned(value);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ── Camera feed ───────────────────────────────────────────────
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error, _) => _PermissionError(
              error: error,
              onCancel: widget.onCancel,
            ),
          ),

          // ── Dimmed overlay with a clear scanning window ───────────────
          const _ScannerOverlay(),

          // ── Top bar: back button + title ──────────────────────────────
          SafeArea(
            child: Column(
              children: [
                Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: GestureDetector(
                        onTap: widget.onCancel,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.4),
                            borderRadius: AppRadii.smallAll,
                          ),
                          child: const Icon(
                            Icons.arrow_back,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                    const Spacer(),
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: GestureDetector(
                        onTap: () => _controller.toggleTorch(),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.4),
                            borderRadius: AppRadii.smallAll,
                          ),
                          child: const Icon(
                            Icons.flash_on,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Semantics(
                    liveRegion: _sawUnrelatedCode,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        // Keeps the text legible whatever the camera is
                        // pointed at, in both themes.
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: AppRadii.mediumAll,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_sawUnrelatedCode) ...[
                            const Icon(
                              Icons.error_outline_rounded,
                              size: 18,
                              color: Colors.white,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                          ],
                          Flexible(
                            child: Text(
                              _sawUnrelatedCode
                                  ? context.l10n.qrScanNotEnrollment
                                  : context.l10n.qrScanHint,
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Dims the screen and punches out a square window with a brand-coloured frame.
class _ScannerOverlay extends StatelessWidget {
  const _ScannerOverlay();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 240,
        height: 240,
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.brandPrimary, width: 3),
          borderRadius: AppRadii.mediumAll,
        ),
      ),
    );
  }
}

class _PermissionError extends StatelessWidget {
  const _PermissionError({required this.error, required this.onCancel});

  final MobileScannerException error;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final bool denied =
        error.errorCode == MobileScannerErrorCode.permissionDenied;
    final l10n = context.l10n;
    return Container(
      color: Colors.black,
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.no_photography_outlined,
              color: Colors.white70,
              size: 48,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              denied ? l10n.qrPermissionDenied : l10n.qrCameraUnavailable,
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: Colors.white),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(label: l10n.actionGoBack, onPressed: onCancel),
          ],
        ),
      ),
    );
  }
}
