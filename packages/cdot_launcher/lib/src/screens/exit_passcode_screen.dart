import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/launcher_providers.dart';

/// Numeric 8-digit passcode screen for admin exit from kiosk.
///
/// Rate-limiting after 5 failed attempts is enforced by the controller; this
/// screen simply reflects the resulting lockout state.
class ExitPasscodeScreen extends ConsumerStatefulWidget {
  const ExitPasscodeScreen({
    super.key,
    required this.onSuccess,
    this.onCancel,
    this.requiredLength = 8,
  });

  final VoidCallback onSuccess;
  final VoidCallback? onCancel;
  final int requiredLength;

  @override
  ConsumerState<ExitPasscodeScreen> createState() =>
      _ExitPasscodeScreenState();
}

class _ExitPasscodeScreenState extends ConsumerState<ExitPasscodeScreen> {
  String _entered = '';
  bool _submitting = false;

  /// Only one failure mode exists here, so a flag is enough — the message text
  /// is resolved in `build` so it follows the active locale.
  bool _incorrect = false;

  void _append(String digit) {
    if (_submitting) return;
    if (_entered.length >= widget.requiredLength) return;
    setState(() {
      _entered = _entered + digit;
      _incorrect = false;
    });
    if (_entered.length == widget.requiredLength) {
      _submit();
    }
  }

  void _deleteLast() {
    if (_entered.isEmpty) return;
    setState(() => _entered = _entered.substring(0, _entered.length - 1));
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    final controller = ref.read(launcherControllerProvider);
    final ok = await controller.submitExitPasscode(_entered);
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _entered = '';
    });
    if (ok) {
      // Leaving kiosk is the whole point of this screen — drop lock-task
      // before handing control back to the caller. No-op on the mock.
      await controller.exitKiosk();
      if (!mounted) return;
      widget.onSuccess();
    } else {
      setState(() => _incorrect = true);
      SemanticHelpers.announce(context, context.l10n.launcherIncorrectPasscode);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final l10n = context.l10n;
    final state = ref.watch(launcherStateProvider).maybeWhen(
          data: (s) => s,
          orElse: () => null,
        );
    final bool lockedOut = state?.isLockedOutFromPasscode ?? false;

    return AppScaffold(
      appBar: AppAppBar(
        title: l10n.launcherAdminExit,
        leading: widget.onCancel == null
            ? null
            : IconButton(
                icon: const Icon(Icons.close),
                onPressed: widget.onCancel,
                tooltip: l10n.actionCancel,
              ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  l10n.launcherEnterPasscode(widget.requiredLength),
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.lg),
                _DotsIndicator(
                  filled: _entered.length,
                  total: widget.requiredLength,
                  error: _incorrect,
                ),
                const SizedBox(height: AppSpacing.lg),
                if (lockedOut)
                  AppStatusChip(
                    label: l10n.launcherTooManyAttempts,
                    tone: AppStatusTone.danger,
                    icon: Icons.hourglass_bottom,
                  )
                else if (_incorrect)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      l10n.launcherIncorrectPasscode,
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: AppColors.danger),
                    ),
                  ),
                const SizedBox(height: AppSpacing.lg),
                _Keypad(
                  enabled: !lockedOut && !_submitting,
                  onDigit: _append,
                  onDelete: _deleteLast,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DotsIndicator extends StatelessWidget {
  const _DotsIndicator({
    required this.filled,
    required this.total,
    required this.error,
  });
  final int filled;
  final int total;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final Color fill = error ? AppColors.danger : AppColors.brandPrimary;
    final Color empty = Theme.of(context).colorScheme.outline;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(total, (i) {
        return Container(
          width: 12,
          height: 12,
          margin: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: i < filled ? fill : Colors.transparent,
            shape: BoxShape.circle,
            border: Border.all(color: i < filled ? fill : empty, width: 1.5),
          ),
        );
      }),
    );
  }
}

class _Keypad extends StatelessWidget {
  const _Keypad({
    required this.enabled,
    required this.onDigit,
    required this.onDelete,
  });
  final bool enabled;
  final ValueChanged<String> onDigit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    Widget digit(String d) => _KeypadButton(
          label: d,
          onTap: enabled ? () => onDigit(d) : null,
        );
    return Column(
      children: [
        Row(children: [digit('1'), digit('2'), digit('3')]),
        Row(children: [digit('4'), digit('5'), digit('6')]),
        Row(children: [digit('7'), digit('8'), digit('9')]),
        Row(
          children: [
            const Expanded(child: SizedBox()),
            digit('0'),
            _KeypadButton.icon(
              icon: Icons.backspace_outlined,
              semanticLabel: context.l10n.actionDelete,
              onTap: enabled ? onDelete : null,
            ),
          ],
        ),
      ],
    );
  }
}

class _KeypadButton extends StatelessWidget {
  const _KeypadButton({required this.label, required this.onTap})
      : icon = null,
        semanticLabel = null;

  const _KeypadButton.icon({
    required this.icon,
    required this.onTap,
    required this.semanticLabel,
  }) : label = null;

  final String? label;
  final IconData? icon;
  final String? semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxs),
        child: Semantics(
          button: true,
          label: label ?? semanticLabel,
          child: Material(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: AppRadii.cardAll,
            child: InkWell(
              onTap: onTap,
              borderRadius: AppRadii.cardAll,
              child: SizedBox(
                height: 64,
                child: Center(
                  child: icon != null
                      ? Icon(icon, size: 24)
                      : Text(
                          label!,
                          style: theme.textTheme.displayMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
