import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';

class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final l10n = context.l10n;
    return AppScaffold(
      appBar: AppAppBar(title: l10n.supportTitle),
      body: ListView(
        children: [
          AppSectionHeader(label: l10n.supportSectionContactIt),
          AppListTile(
            title: l10n.supportCallHelpdesk,
            subtitle: '+91 80 2222 1234',
            leading: Icon(
              Icons.phone_outlined,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {},
          ),
          AppListTile(
            title: l10n.supportEmailIt,
            subtitle: 'helpdesk@cdot.in',
            leading: Icon(
              Icons.mail_outlined,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {},
          ),
          AppSectionHeader(label: l10n.supportSectionReportIssue),
          const Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: _IssueForm(),
          ),
          AppSectionHeader(label: l10n.supportSectionFaq),
          _FaqItem(
            question: l10n.supportFaqResetQuestion,
            answer: l10n.supportFaqResetAnswer,
          ),
          _FaqItem(
            question: l10n.supportFaqRequiredQuestion,
            answer: l10n.supportFaqRequiredAnswer,
          ),
          _FaqItem(
            question: l10n.supportFaqDataQuestion,
            answer: l10n.supportFaqDataAnswer,
          ),
          AppSectionHeader(label: l10n.supportSectionAbout),
          AppListTile(
            title: l10n.specVersion,
            subtitle: '1.0.0 · build 1',
            leading: Icon(
              Icons.info_outline,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          AppListTile(
            title: l10n.supportTermsOfService,
            leading: Icon(
              Icons.article_outlined,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {},
          ),
          AppListTile(
            title: l10n.supportPrivacyPolicy,
            leading: Icon(
              Icons.privacy_tip_outlined,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {},
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }
}

/// Stable identity for the issue categories. The dropdown's *value* must not be
/// the display string — switching language would otherwise leave the selection
/// pointing at a label that no longer exists in the entry list.
enum _IssueCategory {
  app,
  network,
  device,
  policy,
  other;

  String label(AppLocalizations l10n) => switch (this) {
        _IssueCategory.app => l10n.supportCategoryApp,
        _IssueCategory.network => l10n.supportCategoryNetwork,
        _IssueCategory.device => l10n.supportCategoryDevice,
        _IssueCategory.policy => l10n.supportCategoryPolicy,
        _IssueCategory.other => l10n.supportCategoryOther,
      };
}

class _IssueForm extends StatefulWidget {
  const _IssueForm();

  @override
  State<_IssueForm> createState() => _IssueFormState();
}

class _IssueFormState extends State<_IssueForm> {
  _IssueCategory _category = _IssueCategory.app;
  final TextEditingController _description = TextEditingController();
  bool _submitting = false;
  bool _submitted = false;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_description.text.trim().isEmpty) return;
    setState(() => _submitting = true);
    await Future<void>.delayed(const Duration(seconds: 1));
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _submitted = true;
      _description.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (_submitted) {
      return AppCard(
        child: Row(
          children: [
            const Icon(Icons.check_circle, color: AppColors.success),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                l10n.supportSubmitted,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            AppButton(
              label: l10n.actionNew,
              size: AppButtonSize.small,
              variant: AppButtonVariant.tertiary,
              onPressed: () => setState(() => _submitted = false),
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownMenu<_IssueCategory>(
          // Keyed on the locale so the menu rebuilds its labels on a language
          // switch instead of holding the previously rendered text.
          key: ValueKey(l10n.localeName),
          initialSelection: _category,
          label: Text(l10n.supportCategory),
          onSelected: (v) => setState(() => _category = v ?? _category),
          dropdownMenuEntries: [
            for (final c in _IssueCategory.values)
              DropdownMenuEntry(value: c, label: c.label(l10n)),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        AppTextField(
          label: l10n.supportDescribeLabel,
          hintText: l10n.supportDescribeHint,
          controller: _description,
          maxLines: 4,
          required: true,
        ),
        const SizedBox(height: AppSpacing.md),
        AppButton(
          label: l10n.actionSubmit,
          onPressed: _submitting ? null : _submit,
          loading: _submitting,
          expand: true,
        ),
      ],
    );
  }
}

class _FaqItem extends StatelessWidget {
  const _FaqItem({required this.question, required this.answer});
  final String question;
  final String answer;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xxs,
      ),
      child: AppCard(
        padding: AppCardPadding.compact,
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          childrenPadding: const EdgeInsets.fromLTRB(
            AppSpacing.xs,
            0,
            AppSpacing.xs,
            AppSpacing.sm,
          ),
          title: Text(question,
              style: Theme.of(context).textTheme.titleMedium),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [Text(answer)],
        ),
      ),
    );
  }
}
