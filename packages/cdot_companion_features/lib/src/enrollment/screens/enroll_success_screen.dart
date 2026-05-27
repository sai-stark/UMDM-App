import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';

class EnrollSuccessScreen extends StatefulWidget {
  const EnrollSuccessScreen({
    super.key,
    required this.onContinue,
    this.summary = const [
      'Device registered with C-DOT',
      'Policy applied successfully',
      'Work apps are ready to install',
    ],
  });

  final VoidCallback onContinue;
  final List<String> summary;

  @override
  State<EnrollSuccessScreen> createState() => _EnrollSuccessScreenState();
}

class _EnrollSuccessScreenState extends State<EnrollSuccessScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );
  late final Animation<double> _scale = CurvedAnimation(
    parent: _ctrl,
    curve: Curves.elasticOut,
  );
  late final Animation<double> _fade = CurvedAnimation(
    parent: _ctrl,
    curve: const Interval(0.4, 1.0),
  );

  @override
  void initState() {
    super.initState();
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return AppScaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Top gradient section ──────────────────────────────────────
          Expanded(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF064E3B), Color(0xFF065F46)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Animated success icon
                  ScaleTransition(
                    scale: _scale,
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        size: 52,
                        color: Color(0xFF6EE7B7),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  FadeTransition(
                    opacity: _fade,
                    child: Column(
                      children: [
                        Text(
                          "You're all set",
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Your device is enrolled and ready.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.white70,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Bottom summary + CTA — scrollable to avoid overflow ───────
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.xl,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Summary items
                  ...widget.summary.asMap().entries.map((entry) {
                    final delay = entry.key * 0.15;
                    return AnimatedBuilder(
                      animation: _ctrl,
                      builder: (_, child) {
                        final t = ((_ctrl.value - delay) / (1.0 - delay))
                            .clamp(0.0, 1.0);
                        return Opacity(
                          opacity: t,
                          child: Transform.translate(
                            offset: Offset(0, 16 * (1 - t)),
                            child: child,
                          ),
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: AppColors.success.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.check_rounded,
                                size: 14,
                                color: AppColors.success,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                entry.value,
                                style: theme.textTheme.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),

                  const SizedBox(height: AppSpacing.lg),

                  // CTA
                  AppButton(
                    label: 'Go to dashboard',
                    onPressed: widget.onContinue,
                    size: AppButtonSize.large,
                    expand: true,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
