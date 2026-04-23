import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';

class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AppScaffold(
      appBar: const AppAppBar(title: 'Support'),
      body: ListView(
        children: [
          const AppSectionHeader(label: 'Contact IT'),
          AppListTile(
            title: 'Call helpdesk',
            subtitle: '+91 80 2222 1234',
            leading: Icon(
              Icons.phone_outlined,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {},
          ),
          AppListTile(
            title: 'Email IT',
            subtitle: 'helpdesk@cdot.in',
            leading: Icon(
              Icons.mail_outlined,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {},
          ),
          const AppSectionHeader(label: 'Report an issue'),
          const Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: _IssueForm(),
          ),
          const AppSectionHeader(label: 'FAQ'),
          const _FaqItem(
            question: 'How do I reset my enrollment?',
            answer:
                'Contact IT — for security reasons you cannot reset enrollment yourself.',
          ),
          const _FaqItem(
            question: 'Why is an app marked Required?',
            answer:
                'Your administrator has configured this app as mandatory for your role.',
          ),
          const _FaqItem(
            question: 'What data does MDM collect?',
            answer:
                'Device identifiers, compliance state, and list of managed apps. See the privacy policy for details.',
          ),
          const AppSectionHeader(label: 'About'),
          AppListTile(
            title: 'Version',
            subtitle: '1.0.0 · build 1',
            leading: Icon(
              Icons.info_outline,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          AppListTile(
            title: 'Terms of service',
            leading: Icon(
              Icons.article_outlined,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {},
          ),
          AppListTile(
            title: 'Privacy policy',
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

class _IssueForm extends StatefulWidget {
  const _IssueForm();

  @override
  State<_IssueForm> createState() => _IssueFormState();
}

class _IssueFormState extends State<_IssueForm> {
  String _category = 'App issue';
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
    if (_submitted) {
      return AppCard(
        child: Row(
          children: [
            const Icon(Icons.check_circle, color: AppColors.success),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'Thanks — IT will follow up shortly.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            AppButton(
              label: 'New',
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
        DropdownMenu<String>(
          initialSelection: _category,
          label: const Text('Category'),
          onSelected: (v) => setState(() => _category = v ?? _category),
          dropdownMenuEntries: const [
            DropdownMenuEntry(value: 'App issue', label: 'App issue'),
            DropdownMenuEntry(value: 'Network issue', label: 'Network issue'),
            DropdownMenuEntry(value: 'Device issue', label: 'Device issue'),
            DropdownMenuEntry(value: 'Policy question', label: 'Policy question'),
            DropdownMenuEntry(value: 'Other', label: 'Other'),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        AppTextField(
          label: 'Describe the issue',
          hintText: 'What happened and when?',
          controller: _description,
          maxLines: 4,
          required: true,
        ),
        const SizedBox(height: AppSpacing.md),
        AppButton(
          label: 'Submit',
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
