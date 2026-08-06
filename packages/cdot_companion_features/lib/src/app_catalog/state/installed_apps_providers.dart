import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../profile/models/android_profile.dart';
import '../../profile/state/profile_providers.dart';
import '../models/device_application.dart';
import '../models/installed_app.dart';
import '../services/installed_apps_service.dart';
import 'device_applications_providers.dart';

/// One service instance per container, so its icon cache survives rebuilds and
/// is shared by every screen that renders an app row.
final installedAppsServiceProvider = Provider<InstalledAppsService>(
  (ref) => InstalledAppsService(),
);

/// What the device's own package manager reports right now.
///
/// Never fails: on a platform without the channel this resolves to an empty
/// list, and the apps screen simply drops the sections that depend on it.
final installedAppsProvider = FutureProvider<List<InstalledApp>>((ref) async {
  final apps = await ref.watch(installedAppsServiceProvider).listApps();
  debugPrint('[InstalledApps] device reports ${apps.length} package(s).');
  return apps;
});

/// What a work app's row offers to do, once policy and the handset are read
/// together. This is the device's truth, not the profile's intent: a
/// FORCE_INSTALLED policy whose package never landed is [available], because
/// installing it is the thing the person holding the phone can still do.
enum WorkAppStatus {
  /// On the handset now.
  installed,

  /// Not on the handset, and policy permits installing it from the store.
  available,

  /// Policy forbids it. Nothing to offer, and offering it would be a lie.
  blocked,

  /// The package manager could not be asked (no channel on this platform), so
  /// presence is unknown. Never rendered as an absence.
  unknown,
}

/// A policy-managed app, paired with whatever the console inventory and the
/// handset each know about the same package.
@immutable
class WorkApp {
  const WorkApp({
    required this.policy,
    this.inventory,
    this.local,
    this.installedLocally,
  });

  final ApplicationPolicy policy;

  /// The console's inventory entry for this package, when it has one.
  final DeviceApplication? inventory;

  /// The handset's own entry for this package, when it is installed here. What
  /// makes "open it" answerable — only this side knows about launcher
  /// activities.
  final InstalledApp? local;

  /// Whether the device's package manager sees the package. Null when the
  /// device inventory is unavailable, which is different from "not installed"
  /// and must not be rendered as an absence.
  final bool? installedLocally;

  String get packageName => policy.packageName ?? '';

  String get label {
    final name = policy.applicationName;
    if (name != null && name.trim().isNotEmpty) return name;
    return packageName.isNotEmpty ? packageName : 'App';
  }

  /// Policy pushed this one; the user cannot decline it.
  bool get isRequired => policy.installType == 'FORCE_INSTALLED';

  WorkAppStatus get status {
    if (policy.installType == 'BLOCKED') return WorkAppStatus.blocked;
    return switch (installedLocally) {
      true => WorkAppStatus.installed,
      false => WorkAppStatus.available,
      null => WorkAppStatus.unknown,
    };
  }

  /// True when the store listing is worth showing for an app already here.
  ///
  /// Tapping a work app always goes to the store, never to the app itself: this
  /// screen is the catalogue record, and the launcher is where apps get opened.
  /// Excluded for [WorkAppStatus.blocked] — policy forbids the install, so a
  /// store link would invite one — and for [WorkAppStatus.unknown], which has
  /// no store to hand the package to either.
  bool get canViewInStore =>
      packageName.isNotEmpty && status == WorkAppStatus.installed;

  /// True when handing the package to a store is the useful thing to do.
  ///
  /// Deliberately false for [WorkAppStatus.unknown]: a platform that cannot
  /// answer "is it installed" has no store to hand it to either, and an install
  /// affordance next to a state nobody knows would be a guess.
  bool get canInstall =>
      packageName.isNotEmpty && status == WorkAppStatus.available;
}

/// Everything the apps screen renders, assembled from the three sources that
/// each know a different part of the truth:
///
///  * the **effective profile** — which apps IT pushed, and how (work apps);
///  * the **console inventory** — what the backend last synced from the device;
///  * the **package manager** — what is actually on the handset right now.
///
/// The third is what makes drift visible: a package present locally but absent
/// from the console inventory has not been reported yet, and saying so is more
/// honest than a list that silently omits it.
@immutable
class AppsView {
  const AppsView({
    required this.work,
    required this.userApps,
    required this.systemApps,
    required this.unsynced,
    required this.inventoryCount,
    required this.deviceInventoryAvailable,
  });

  /// Profile-managed apps, deduplicated by package (a profile can carry more
  /// than one policy for the same app across versions).
  final List<WorkApp> work;

  /// Console inventory the user can recognise — launchable or user-facing.
  final List<DeviceApplication> userApps;

  /// Console inventory that is factory system plumbing. Kept, never hidden,
  /// but tucked behind a disclosure so it doesn't bury the rest.
  final List<DeviceApplication> systemApps;

  /// Installed here, absent from the console inventory: not yet synced.
  final List<InstalledApp> unsynced;

  /// Total rows the console reported, before the user/system split.
  final int inventoryCount;

  /// False when the platform has no package manager channel (desktop, tests),
  /// in which case [unsynced] is empty because it is unknowable, not because
  /// everything is in sync.
  final bool deviceInventoryAvailable;
}

/// Composes [deviceApplicationsProvider], [deviceProfileProvider] and
/// [installedAppsProvider] into the shape the apps screen renders.
///
/// Only the console inventory is load-bearing: a profile that fails to resolve
/// (an unassigned device) or a platform with no package manager just removes
/// its own section instead of taking the whole screen down with it.
final appsViewProvider = FutureProvider<AppsView>((ref) async {
  final inventory = await ref.watch(deviceApplicationsProvider.future);

  List<ApplicationPolicy> policies = const [];
  try {
    policies = (await ref.watch(deviceProfileProvider.future)).applications;
  } catch (e) {
    debugPrint('[AppsView] profile unavailable ($e) — hiding work apps.');
  }

  final installed = await ref.watch(installedAppsProvider.future);
  final deviceInventoryAvailable = installed.isNotEmpty;

  final localByPackage = {for (final a in installed) a.packageName: a};
  final inventoryByPackage = <String, DeviceApplication>{};
  for (final a in inventory) {
    final pkg = a.packageName;
    if (pkg != null && pkg.isNotEmpty) inventoryByPackage[pkg] = a;
  }

  // ── Work apps ─────────────────────────────────────────────────────────────
  // A profile commonly carries several policies for one package (one per
  // published version). The newest wins; the rest would only repeat the row.
  final newestPolicy = <String, ApplicationPolicy>{};
  final policyOrder = <String>[];
  for (final p in policies) {
    final pkg = p.packageName;
    if (pkg == null || pkg.isEmpty) continue;
    final existing = newestPolicy[pkg];
    if (existing == null) {
      policyOrder.add(pkg);
      newestPolicy[pkg] = p;
      continue;
    }
    final a = p.modificationTime;
    final b = existing.modificationTime;
    if (a != null && (b == null || a.isAfter(b))) newestPolicy[pkg] = p;
  }

  final work = [
    for (final pkg in policyOrder)
      WorkApp(
        policy: newestPolicy[pkg]!,
        inventory: inventoryByPackage[pkg],
        local: localByPackage[pkg],
        installedLocally:
            deviceInventoryAvailable ? localByPackage.containsKey(pkg) : null,
      ),
  ]..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));

  // ── Console inventory, split by what the user would recognise ─────────────
  final userApps = <DeviceApplication>[];
  final systemApps = <DeviceApplication>[];
  for (final a in inventory) {
    final local = a.packageName == null ? null : localByPackage[a.packageName];
    final recognisable = a.isUserFacing || (local?.launchable ?? false);
    (recognisable ? userApps : systemApps).add(a);
  }
  int byLabel(DeviceApplication a, DeviceApplication b) =>
      a.label.toLowerCase().compareTo(b.label.toLowerCase());
  userApps.sort(byLabel);
  systemApps.sort(byLabel);

  // ── Drift: on the device, unknown to the console ──────────────────────────
  final unsynced = installed
      .where((a) => !inventoryByPackage.containsKey(a.packageName))
      .toList()
    // Apps the user can actually open first — those are the ones a missing
    // sync is worth noticing.
    ..sort((a, b) {
      if (a.launchable != b.launchable) return a.launchable ? -1 : 1;
      return a.label.toLowerCase().compareTo(b.label.toLowerCase());
    });

  debugPrint('[AppsView] ${work.length} work · ${userApps.length} user · '
      '${systemApps.length} system · ${unsynced.length} unsynced');

  return AppsView(
    work: work,
    userApps: userApps,
    systemApps: systemApps,
    unsynced: unsynced,
    inventoryCount: inventory.length,
    deviceInventoryAvailable: deviceInventoryAvailable,
  );
});
