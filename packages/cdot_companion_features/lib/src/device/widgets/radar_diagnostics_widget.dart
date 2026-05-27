import 'dart:math' as math;
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';

/// A sophisticated, high-tech telemetry widget depicting real-time GPS sync.
///
/// Refined with an elegant, minimalist circular sonar grid and a smooth, rotating
/// radar sector. Intentionally avoids glowing sci-fi neon colors to remain clean
/// and professional for enterprise diagnostics.
class RadarDiagnosticsWidget extends StatefulWidget {
  const RadarDiagnosticsWidget({
    super.key,
    this.height = 150,
    this.isActive = true,
  });

  final double height;
  final bool isActive;

  @override
  State<RadarDiagnosticsWidget> createState() => _RadarDiagnosticsWidgetState();
}

class _RadarDiagnosticsWidgetState extends State<RadarDiagnosticsWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
    if (widget.isActive) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant RadarDiagnosticsWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive != oldWidget.isActive) {
      if (widget.isActive) {
        _controller.repeat();
      } else {
        _controller.stop();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      height: widget.height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F111A) : const Color(0xFFF9FAFB),
        borderRadius: AppRadii.cardAll,
        border: Border.all(
          color: isDark
              ? theme.colorScheme.outline.withValues(alpha: 0.5)
              : theme.colorScheme.outline,
        ),
      ),
      child: ClipRRect(
        borderRadius: AppRadii.cardAll,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            return CustomPaint(
              painter: _RadarPainter(
                angle: _controller.value * 2 * math.pi,
                pulse: _controller.value,
                themeColor: theme.colorScheme.primary,
                isDark: isDark,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  _RadarPainter({
    required this.angle,
    required this.pulse,
    required this.themeColor,
    required this.isDark,
  });

  final double angle;
  final double pulse;
  final Color themeColor;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = math.min(size.width, size.height) * 0.45;

    final ringPaint = Paint()
      ..color = themeColor.withValues(alpha: isDark ? 0.12 : 0.06)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // 1. Paint clean, concentric grid rings
    canvas.drawCircle(center, maxRadius * 0.33, ringPaint);
    canvas.drawCircle(center, maxRadius * 0.66, ringPaint);
    canvas.drawCircle(center, maxRadius, ringPaint);

    // 2. Paint horizontal and vertical crosshair indicators
    final linePaint = Paint()
      ..color = themeColor.withValues(alpha: isDark ? 0.08 : 0.04)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawLine(
      Offset(center.dx - maxRadius, center.dy),
      Offset(center.dx + maxRadius, center.dy),
      linePaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - maxRadius),
      Offset(center.dx, center.dy + maxRadius),
      linePaint,
    );

    // 3. Paint smooth rotating gradient sweep sector
    final sweepPaint = Paint()
      ..shader = SweepGradient(
        colors: [
          themeColor.withValues(alpha: 0.20),
          themeColor.withValues(alpha: 0.05),
          Colors.transparent,
          Colors.transparent,
        ],
        stops: const [0.0, 0.1, 0.15, 1.0],
        transform: GradientRotation(angle - 0.4),
      ).createShader(Rect.fromCircle(center: center, radius: maxRadius))
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, maxRadius, sweepPaint);

    // 4. Paint central pulsing beacon
    final double pulseRadius = maxRadius * 0.30 * pulse;
    final pulsePaint = Paint()
      ..color = const Color(0xFF10B981).withValues(alpha: 1.0 - pulse) // Emerald success pulse
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(center, pulseRadius, pulsePaint);

    // Solid central coordinates pin (emerald active marker)
    final pinPaint = Paint()
      ..color = const Color(0xFF10B981)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 4, pinPaint);

    // Core pulsing glow ring around the coordinates pin
    final glowPaint = Paint()
      ..color = const Color(0xFF10B981).withValues(alpha: 0.2)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 8, glowPaint);
  }

  @override
  bool shouldRepaint(covariant _RadarPainter oldDelegate) {
    return oldDelegate.angle != angle || oldDelegate.pulse != pulse;
  }
}
