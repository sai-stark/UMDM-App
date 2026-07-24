import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_config_entry.dart';
import '../services/managed_config_delegate_service.dart';
import '../services/managed_config_repository.dart';
import '../services/managed_config_resolver.dart';

// ── Singletons ────────────────────────────────────────────────────────────────

final managedConfigDelegateServiceProvider =
    Provider<ManagedConfigDelegateService>((_) => ManagedConfigDelegateService());

final managedConfigResolverProvider =
    Provider<ManagedConfigResolver>((_) => const ManagedConfigResolver());

/// Backend URL comes from the existing MDM managed config.
/// Override this provider in tests or when you have a fixed base URL.
final managedConfigBaseUrlProvider = Provider<String>((_) {
  // TODO: wire this from mdmConfigProvider once backend is live
  return 'https://cmdm.cdot.in/uemb';
});

final managedConfigRepositoryProvider = Provider<ManagedConfigRepository>((ref) {
  return ManagedConfigRepository(
    baseUrl: ref.watch(managedConfigBaseUrlProvider),
  );
});

// ── User Attributes ───────────────────────────────────────────────────────────

/// Fetches user-specific attribute values (email, domain, etc.) from the backend.
/// Falls back to an empty [UserAttributes] if the endpoint isn't live yet.
final userAttributesProvider = FutureProvider<UserAttributes>((ref) async {
  final repo = ref.watch(managedConfigRepositoryProvider);
  return repo.fetchUserAttributes();
});

// ── Core: resolve & apply pipeline ───────────────────────────────────────────

/// Holds the current state of the full resolve-and-apply operation.
class ManagedConfigState {
  final bool isLoading;
  final String? error;
  final List<AppConfigEntry> entries;
  final DateTime? lastAppliedAt;

  const ManagedConfigState({
    this.isLoading = false,
    this.error,
    this.entries = const [],
    this.lastAppliedAt,
  });

  ManagedConfigState copyWith({
    bool? isLoading,
    String? error,
    List<AppConfigEntry>? entries,
    DateTime? lastAppliedAt,
  }) {
    return ManagedConfigState(
      isLoading: isLoading ?? this.isLoading,
      error: error,
      entries: entries ?? this.entries,
      lastAppliedAt: lastAppliedAt ?? this.lastAppliedAt,
    );
  }
}

/// Notifier that orchestrates the full read → resolve → write pipeline.
///
/// Triggered automatically whenever the DPC pushes a new config
/// (via [ManagedConfigDelegateService.restrictionsChangedStream]).
class ManagedConfigNotifier extends AsyncNotifier<ManagedConfigState> {
  StreamSubscription<void>? _subscription;

  @override
  Future<ManagedConfigState> build() async {
    final delegateService = ref.watch(managedConfigDelegateServiceProvider);

    // Listen for DPC-push events and re-run the pipeline automatically.
    _subscription?.cancel();
    _subscription = delegateService.restrictionsChangedStream.listen(
      (_) {
        debugPrint('[ManagedConfig] Restrictions changed — re-running pipeline');
        _runPipeline();
      },
      onError: (e) {
        debugPrint('[ManagedConfig] restrictionsChangedStream error: $e');
      },
    );

    ref.onDispose(() => _subscription?.cancel());

    // Run once on startup to catch any config that was pushed before app launch.
    return _buildInitialState();
  }

  Future<ManagedConfigState> _buildInitialState() async {
    try {
      final entries = await _fetchAndResolve();
      return ManagedConfigState(entries: entries, lastAppliedAt: DateTime.now());
    } catch (e) {
      return ManagedConfigState(error: e.toString());
    }
  }

  /// Manually trigger the full pipeline (e.g. from a refresh button).
  Future<void> refresh() => _runPipeline();

  Future<void> _runPipeline() async {
    state = AsyncData(
      state.valueOrNull?.copyWith(isLoading: true) ??
          const ManagedConfigState(isLoading: true),
    );

    try {
      final entries = await _fetchAndResolve();
      state = AsyncData(ManagedConfigState(
        entries: entries,
        lastAppliedAt: DateTime.now(),
      ));
    } catch (e, st) {
      debugPrint('[ManagedConfig] pipeline error: $e\n$st');
      state = AsyncData(
        state.valueOrNull?.copyWith(isLoading: false, error: e.toString()) ??
            ManagedConfigState(error: e.toString()),
      );
    }
  }

  /// Fetches raw configs from the backend, resolves wildcards, and pushes
  /// resolved configs back to each target app via [ManagedConfigDelegateService].
  Future<List<AppConfigEntry>> _fetchAndResolve() async {
    final repo = ref.read(managedConfigRepositoryProvider);
    final delegateService = ref.read(managedConfigDelegateServiceProvider);
    final resolver = ref.read(managedConfigResolverProvider);

    // 1. Get user attributes for wildcard substitution.
    final attributes = await repo.fetchUserAttributes();

    // 2. Get the list of managed apps from the backend.
    final appEntries = await repo.fetchManagedApps();

    final results = <AppConfigEntry>[];

    for (final entry in appEntries) {
      try {
        // 3. Fetch the current raw bundle from the device for this app.
        final deviceBundle =
            await delegateService.getAppRestrictions(entry.packageName);

        // 4. Merge device bundle with backend template (backend takes priority).
        final merged = <String, dynamic>{...deviceBundle, ...entry.rawConfig};

        // 5. Resolve wildcards.
        final resolved = resolver.resolve(merged, attributes);

        // 6. Push the resolved config back to the device.
        await delegateService.setAppRestrictions(entry.packageName, resolved);

        results.add(entry.copyWith(
          rawConfig: merged,
          resolvedConfig: resolved,
        ));

        debugPrint(
            '[ManagedConfig] ✅ Applied config to ${entry.packageName}');
      } on DelegateNotGrantedException catch (e) {
        // Delegation not yet granted — log and skip, don't crash the pipeline.
        debugPrint('[ManagedConfig] ⚠️  Delegate scope not granted: $e');
        results.add(entry);
      } catch (e) {
        debugPrint(
            '[ManagedConfig] ❌ Failed for ${entry.packageName}: $e');
        results.add(entry);
      }
    }

    return results;
  }
}

/// The main provider. Watch this to drive your UI.
final managedConfigProvider =
    AsyncNotifierProvider<ManagedConfigNotifier, ManagedConfigState>(
  ManagedConfigNotifier.new,
);
