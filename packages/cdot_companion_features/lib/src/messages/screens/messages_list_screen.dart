import 'package:cdot_core/cdot_core.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../state/messages_providers.dart';

class MessagesListScreen extends ConsumerWidget {
  const MessagesListScreen({super.key, required this.onOpen});

  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(mockMessagesProvider);
    final notifier = ref.read(mockMessagesProvider.notifier);
    return AppScaffold(
      appBar: const AppAppBar(title: 'Messages'),
      body: messages.isEmpty
          ? const AppEmptyState(
              title: 'No messages yet',
              message: 'Announcements from IT will appear here.',
              icon: Icons.mail_outline,
            )
          : ListView.separated(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              itemCount: messages.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: AppSpacing.sm),
              itemBuilder: (_, i) {
                final m = messages[i];
                return Dismissible(
                  key: ValueKey(m.id),
                  direction: m.read
                      ? DismissDirection.none
                      : DismissDirection.startToEnd,
                  background: ColoredBox(
                    color: AppColors.brandAccent.withValues(alpha: 0.15),
                    child: const Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: EdgeInsets.all(AppSpacing.md),
                        child: Icon(Icons.mark_email_read_outlined),
                      ),
                    ),
                  ),
                  onDismissed: (_) => notifier.markRead(m.id),
                  child: _MessageTile(message: m, onTap: () => onOpen(m.id)),
                );
              },
            ),
    );
  }
}

class _MessageTile extends StatelessWidget {
  const _MessageTile({required this.message, required this.onTap});
  final Message message;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String when = DateFormat.MMMd().add_jm().format(message.sentAt);
    return AppCard(
      onTap: onTap,
      padding: AppCardPadding.standard,
      semanticLabel:
          '${message.read ? 'Read' : 'Unread'} message from ${message.sender}: ${message.subject}',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 4,
            height: 44,
            margin: const EdgeInsets.only(right: AppSpacing.sm),
            color: message.read ? Colors.transparent : AppColors.brandPrimary,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        message.subject,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: message.read
                              ? FontWeight.w400
                              : FontWeight.w600,
                        ),
                      ),
                    ),
                    if (message.priority == MessagePriority.urgent)
                      const AppStatusChip(
                        label: 'Urgent',
                        tone: AppStatusTone.danger,
                        icon: Icons.priority_high,
                        compact: true,
                      )
                    else if (message.priority == MessagePriority.important)
                      const AppStatusChip(
                        label: 'Important',
                        tone: AppStatusTone.warning,
                        icon: Icons.campaign_outlined,
                        compact: true,
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  message.sender,
                  style: theme.textTheme.labelMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  when,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
