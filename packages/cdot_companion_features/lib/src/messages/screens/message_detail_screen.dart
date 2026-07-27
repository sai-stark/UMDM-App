import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../state/messages_providers.dart';

class MessageDetailScreen extends ConsumerStatefulWidget {
  const MessageDetailScreen({required this.id, super.key});

  final String id;

  @override
  ConsumerState<MessageDetailScreen> createState() =>
      _MessageDetailScreenState();
}

class _MessageDetailScreenState extends ConsumerState<MessageDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(mockMessagesProvider.notifier).markRead(widget.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final message = ref
        .watch(mockMessagesProvider.notifier)
        .byId(widget.id);
    if (message == null) {
      return AppScaffold(
        appBar: AppAppBar(title: l10n.messageTitle),
        body: AppEmptyState(
          title: l10n.messageNotFoundTitle,
          message: l10n.messageNotFoundBody,
          icon: Icons.mail_outline,
        ),
      );
    }
    final ThemeData theme = Theme.of(context);
    return AppScaffold(
      appBar: AppAppBar(title: l10n.messageTitle),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Text(message.subject, style: theme.textTheme.headlineMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(message.sender, style: theme.textTheme.labelMedium),
          Text(
            DateFormat.yMMMMd(l10n.localeName)
                .add_jm()
                .format(message.sentAt),
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(message.body, style: theme.textTheme.bodyLarge),
          if (message.requiresAcknowledgement) ...[
            const SizedBox(height: AppSpacing.xl),
            AppButton(
              label: message.acknowledged
                  ? l10n.messageAcknowledged
                  : l10n.messageAcknowledge,
              onPressed: message.acknowledged
                  ? null
                  : () => ref
                      .read(mockMessagesProvider.notifier)
                      .acknowledge(message.id),
              expand: true,
            ),
          ],
        ],
      ),
    );
  }
}
