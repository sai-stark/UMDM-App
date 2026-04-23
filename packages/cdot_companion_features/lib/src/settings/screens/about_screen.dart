import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AppScaffold(
      appBar: const AppAppBar(title: 'About'),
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
              'CDOT UMDM',
              style: theme.textTheme.headlineMedium,
            ),
          ),
          Center(
            child: Text(
              'Version 1.0.0 · build 1',
              style: theme.textTheme.labelMedium,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          AppListTile(
            title: 'Terms of service',
            trailing: const Icon(Icons.chevron_right),
            onTap: () {},
          ),
          AppListTile(
            title: 'Privacy policy',
            trailing: const Icon(Icons.chevron_right),
            onTap: () {},
          ),
          AppListTile(
            title: 'Open-source licenses',
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showLicensePage(
              context: context,
              applicationName: 'CDOT UMDM',
              applicationVersion: '1.0.0',
            ),
          ),
        ],
      ),
    );
  }
}
