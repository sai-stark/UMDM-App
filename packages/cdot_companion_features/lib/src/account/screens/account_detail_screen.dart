import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/widgets/async_body.dart';
import '../../common/widgets/dossier.dart';
import '../../device/state/device_summary_providers.dart';
import '../models/account_user.dart';
import '../state/account_providers.dart';

/// Who the console says is holding this device, read as a record: the account
/// dossier alongside the device and policy ones.
///
/// It answers one question the other screens cannot: *is this phone registered
/// to me?* Everything on it comes from Keycloak, and nothing on it is editable
/// here, because an end user cannot change their own directory record from a
/// managed handset. A wrong name is an IT ticket, not a form.
class AccountDetailScreen extends ConsumerWidget {
  const AccountDetailScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final accountAsync = ref.watch(accountUserProvider);

    return AppScaffold(
      appBar: AppAppBar(title: l10n.accountTitle),
      body: RefreshIndicator(
        onRefresh: () => retryDeviceData(ref),
        child: AsyncBody<AccountUser>(
          value: accountAsync,
          fallbackTitle: l10n.accountErrorTitle,
          onRetry: () => retryDeviceData(ref),
          builder: (user) => _Report(user: user),
        ),
      ),
    );
  }
}

class _Report extends StatelessWidget {
  const _Report({required this.user});

  final AccountUser user;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final disabled = user.enabled == false;

    int step = 0;
    Widget reveal(Widget child) => Reveal(
          delay: Duration(milliseconds: 55 * step++),
          child: child,
        );

    // Sections are numbered as they are built, and a section with nothing in
    // it is not built at all. A record the console filled in halfway should
    // read as a shorter report, never as a heading over a blank space.
    int sectionNo = 0;
    List<Widget> section(String label, List<Spec> items) {
      if (items.isEmpty) return const [];
      sectionNo++;
      final n = sectionNo;
      return [
        const SizedBox(height: AppSpacing.xl),
        reveal(SectionRule(index: n, label: label)),
        const SizedBox(height: AppSpacing.xs),
        reveal(SpecList(items: items)),
      ];
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        reveal(
          DossierMasthead(
            eyebrow: l10n.accountEyebrow,
            title: user.fullName ?? l10n.accountFallbackName,
            subtitle: user.email,
            // Only a disabled account earns a tone. A working account is the
            // expected state, and colouring it says nothing.
            statusTone: disabled ? DossierTone.warning : DossierTone.neutral,
          ),
        ),

        // A disabled account is the one thing here that explains a problem the
        // user is having, so it is stated once, plainly, up top.
        if (disabled) ...[
          const SizedBox(height: AppSpacing.lg),
          reveal(
            PostureBanner(
              tone: DossierTone.warning,
              icon: Icons.person_off_outlined,
              title: l10n.accountDisabledTitle,
              detail: l10n.accountDisabledDetail,
            ),
          ),
        ],

        ...section(l10n.accountSectionIdentity, [
          if (user.username != null)
            Spec(l10n.accountSpecUsername, user.username!),
          if (user.firstName != null)
            Spec(l10n.accountSpecFirstName, user.firstName!),
          if (user.lastName != null)
            Spec(l10n.accountSpecLastName, user.lastName!),
        ]),

        ...section(l10n.accountSectionContact, [
          if (user.email != null) Spec(l10n.accountSpecEmail, user.email!),
          // Stated only when the console said either way. "Not verified" and
          // "not reported" are different facts, and inventing the first from
          // the second would be a small lie about security.
          if (user.emailVerified != null)
            Spec(
              l10n.accountSpecEmailVerified,
              user.emailVerified!
                  ? l10n.accountValueVerified
                  : l10n.accountValueNotVerified,
            ),
        ]),

        ...section(l10n.accountSectionStatus, [
          if (user.enabled != null)
            Spec(
              l10n.accountSpecSignIn,
              user.enabled!
                  ? l10n.accountValueEnabled
                  : l10n.accountValueDisabled,
            ),
        ]),
      ],
    );
  }
}
