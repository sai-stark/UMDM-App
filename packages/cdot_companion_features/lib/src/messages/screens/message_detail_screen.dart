import 'package:cdot_design_system/cdot_design_system.dart';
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
    final message = ref
        .watch(mockMessagesProvider.notifier)
        .byId(widget.id);
    if (message == null) {
      return const AppScaffold(
        appBar: AppAppBar(title: 'Message'),
        body: AppEmptyState(
          title: 'Message not found',
          message: 'This message may have been removed.',
          icon: Icons.mail_outline,
        ),
      );
    }
    final ThemeData theme = Theme.of(context);
    return AppScaffold(
      appBar: const AppAppBar(title: 'Message'),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Text(message.subject, style: theme.textTheme.headlineMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(message.sender, style: theme.textTheme.labelMedium),
          Text(
            DateFormat.yMMMMd().add_jm().format(message.sentAt),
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
                  ? 'Acknowledged'
                  : 'Acknowledge',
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
