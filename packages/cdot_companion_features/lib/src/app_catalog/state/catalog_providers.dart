import 'package:cdot_core/cdot_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum CatalogFilter { all, installed, available, required }

@immutable
class CatalogState {
  const CatalogState({
    required this.apps,
    required this.filter,
    required this.query,
  });

  const CatalogState.initial()
      : apps = const [],
        filter = CatalogFilter.all,
        query = '';

  final List<ManagedApp> apps;
  final CatalogFilter filter;
  final String query;

  List<ManagedApp> get visible {
    Iterable<ManagedApp> out = apps;
    switch (filter) {
      case CatalogFilter.installed:
        out = out.where((a) => a.isInstalled);
      case CatalogFilter.available:
        out = out.where(
          (a) =>
              a.state == ManagedAppState.available ||
              a.state == ManagedAppState.updateAvailable,
        );
      case CatalogFilter.required:
        out = out.where((a) => a.isRequired);
      case CatalogFilter.all:
        break;
    }
    if (query.trim().isNotEmpty) {
      final q = query.toLowerCase();
      out = out.where((a) => a.name.toLowerCase().contains(q));
    }
    return out.toList();
  }

  CatalogState copyWith({
    List<ManagedApp>? apps,
    CatalogFilter? filter,
    String? query,
  }) {
    return CatalogState(
      apps: apps ?? this.apps,
      filter: filter ?? this.filter,
      query: query ?? this.query,
    );
  }
}

class CatalogController extends StateNotifier<AsyncValue<CatalogState>> {
  CatalogController() : super(const AsyncValue.loading()) {
    load();
  }

  Future<void> load() async {
    state = const AsyncValue.loading();
    await Future<void>.delayed(const Duration(milliseconds: 600));
    state = AsyncValue.data(
      CatalogState(
        apps: _seedApps,
        filter: CatalogFilter.all,
        query: '',
      ),
    );
  }

  void setFilter(CatalogFilter f) {
    state.whenData((s) => state = AsyncValue.data(s.copyWith(filter: f)));
  }

  void setQuery(String q) {
    state.whenData((s) => state = AsyncValue.data(s.copyWith(query: q)));
  }

  Future<void> install(String id) async {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncValue.data(
      current.copyWith(
        apps: [
          for (final a in current.apps)
            if (a.id == id)
              a.copyWith(state: ManagedAppState.installing)
            else
              a,
        ],
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    final settled = state.valueOrNull;
    if (settled == null) return;
    state = AsyncValue.data(
      settled.copyWith(
        apps: [
          for (final a in settled.apps)
            if (a.id == id) a.copyWith(state: ManagedAppState.installed) else a,
        ],
      ),
    );
  }
}

final catalogControllerProvider =
    StateNotifierProvider<CatalogController, AsyncValue<CatalogState>>(
  (ref) => CatalogController(),
);

ManagedApp? findAppById(WidgetRef ref, String id) {
  final s = ref.read(catalogControllerProvider).valueOrNull;
  if (s == null) return null;
  for (final a in s.apps) {
    if (a.id == id) return a;
  }
  return null;
}

// No app catalog API — managed apps are read from the profile instead.
const _seedApps = <ManagedApp>[];
