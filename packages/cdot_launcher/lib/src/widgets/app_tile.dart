import 'package:cdot_core/cdot_core.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';

/// One app icon in the launcher grid. Renders an icon stand-in (first letter)
/// since we don't yet have real package icons to display.
class AppTile extends StatelessWidget {
  const AppTile({
    required this.app,
    required this.onTap,
    super.key,
    this.notificationCount,
  });

  final ManagedApp app;
  final VoidCallback onTap;
  final int? notificationCount;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Semantics(
      button: true,
      label: '${app.name} app',
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadii.cardAll,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.cardAll,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: AppRadii.cardAll,
                        border: Border.all(color: theme.colorScheme.outline),
                      ),
                      alignment: Alignment.center,
                      clipBehavior: Clip.antiAlias,
                      child: app.iconBytes != null
                          ? Image.memory(
                              app.iconBytes!,
                              width: 48,
                              height: 48,
                              fit: BoxFit.contain,
                              gaplessPlayback: true,
                            )
                          : Text(
                              app.name.characters.first.toUpperCase(),
                              style: theme.textTheme.headlineMedium,
                            ),
                    ),
                    if (notificationCount != null)
                      Positioned(
                        top: -4,
                        right: -4,
                        child: AppBadge(
                          count: notificationCount,
                          tone: AppBadgeTone.danger,
                        ),
                      ),
                    if (app.state == ManagedAppState.updateAvailable)
                      Positioned(
                        bottom: -2,
                        right: -2,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: AppColors.warning,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: theme.colorScheme.surface,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  app.name,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
