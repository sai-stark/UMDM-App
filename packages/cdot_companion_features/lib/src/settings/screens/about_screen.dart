import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final l10n = context.l10n;
    return AppScaffold(
      appBar: AppAppBar(title: l10n.aboutTitle),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          Center(
            child: Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
                color: AppColors.brandPrimary,
                borderRadius: AppRadii.modalAll,
              ),
              alignment: Alignment.center,
              child: const Text(
                'C',
                style: TextStyle(
                  color: AppColors.brandOnPrimary,
                  fontSize: 40,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Center(
            child: Text(
              l10n.appTitle,
              style: theme.textTheme.headlineMedium,
            ),
          ),
          Center(
            child: Text(
              l10n.aboutVersion,
              style: theme.textTheme.labelMedium,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          AppListTile(
            title: l10n.supportTermsOfService,
            trailing: const Icon(AppIcons.chevronRight),
            onTap: () {},
          ),
          AppListTile(
            title: l10n.supportPrivacyPolicy,
            trailing: const Icon(AppIcons.chevronRight),
            onTap: () {},
          ),
          AppListTile(
            title: l10n.aboutOpenSourceLicenses,
            trailing: const Icon(AppIcons.chevronRight),
            onTap: () => showLicensePage(
              context: context,
              applicationName: l10n.appTitle,
              applicationVersion: '1.0.0',
            ),
          ),
        ],
      ),
    );
  }
}
