import 'package:cdot_core/cdot_core.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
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
    final unreadCount = messages.where((m) => !m.read).length;
    final ThemeData theme = Theme.of(context);
    final l10n = context.l10n;

    return AppScaffold(
      appBar: AppAppBar(
        title: l10n.messagesTitle,
        actions: [
          if (unreadCount > 0)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.md),
              child: AppStatusChip(
                label: l10n.messagesUnreadCount(unreadCount),
                tone: AppStatusTone.info,
                icon: Icons.mark_email_unread_outlined,
                compact: true,
              ),
            ),
        ],
      ),
      body: messages.isEmpty
          ? AppEmptyState(
              title: l10n.messagesEmptyTitle,
              message: l10n.messagesEmptyBody,
              icon: Icons.mail_outline,
            )
          : CustomScrollView(
              slivers: [
                // ── Unread section ──────────────────────────────────
                if (messages.any((m) => !m.read)) ...[
                  SliverToBoxAdapter(
                    child: AppSectionHeader(label: l10n.messagesSectionUnread),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    sliver: SliverList.separated(
                      itemCount: messages.where((m) => !m.read).length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: AppSpacing.xs),
                      itemBuilder: (_, i) {
                        final m = messages.where((m) => !m.read).toList()[i];
                        return Dismissible(
                          key: ValueKey(m.id),
                          direction: DismissDirection.startToEnd,
                          background: Container(
                            decoration: BoxDecoration(
                              color: AppColors.brandPrimary.withValues(alpha: 0.1),
                              borderRadius: AppRadii.mediumAll,
                            ),
                            alignment: Alignment.centerLeft,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.mark_email_read_outlined,
                                  color: AppColors.brandPrimary,
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Text(
                                  l10n.messagesMarkRead,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: AppColors.brandPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          onDismissed: (_) => notifier.markRead(m.id),
                          child: _MessageTile(
                            message: m,
                            onTap: () => onOpen(m.id),
                          ),
                        );
                      },
                    ),
                  ),
                  const SliverToBoxAdapter(
                    child: SizedBox(height: AppSpacing.sm),
                  ),
                ],

                // ── Read section ─────────────────────────────────────
                if (messages.any((m) => m.read)) ...[
                  SliverToBoxAdapter(
                    child: AppSectionHeader(label: l10n.messagesSectionEarlier),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    sliver: SliverList.separated(
                      itemCount: messages.where((m) => m.read).length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: AppSpacing.xs),
                      itemBuilder: (_, i) {
                        final m = messages.where((m) => m.read).toList()[i];
                        return _MessageTile(
                          message: m,
                          onTap: () => onOpen(m.id),
                        );
                      },
                    ),
                  ),
                ],

                const SliverToBoxAdapter(
                  child: SizedBox(height: AppSpacing.xl),
                ),
              ],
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
    final l10n = context.l10n;
    final String when =
        DateFormat.MMMd(l10n.localeName).add_jm().format(message.sentAt);
    final bool unread = !message.read;

    return AppCard(
      onTap: onTap,
      semanticLabel: unread
          ? l10n.messageSemanticUnread(message.sender, message.subject)
          : l10n.messageSemanticRead(message.sender, message.subject),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Avatar-style sender icon ──────────────────────────────
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.brandPrimary.withValues(alpha: unread ? 0.12 : 0.06),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                message.sender.isNotEmpty
                    ? message.sender[0].toUpperCase()
                    : 'I',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: AppColors.brandPrimary.withValues(alpha: unread ? 1.0 : 0.5),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),

          // ── Content ───────────────────────────────────────────────
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        message.subject,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight:
                              unread ? FontWeight.w600 : FontWeight.w400,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    if (message.priority == MessagePriority.urgent)
                      AppStatusChip(
                        label: l10n.messagePriorityUrgent,
                        tone: AppStatusTone.danger,
                        icon: Icons.priority_high,
                        compact: true,
                      )
                    else if (message.priority == MessagePriority.important)
                      AppStatusChip(
                        label: l10n.messagePriorityImportant,
                        tone: AppStatusTone.warning,
                        icon: Icons.campaign_outlined,
                        compact: true,
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        message.sender,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Text(
                      when,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // ── Unread dot ────────────────────────────────────────────
          if (unread)
            Padding(
              padding: const EdgeInsets.only(left: AppSpacing.xs, top: 4),
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: AppColors.brandPrimary,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
