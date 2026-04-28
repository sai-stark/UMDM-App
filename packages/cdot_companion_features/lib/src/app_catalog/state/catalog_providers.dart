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
          (a) => a.state == ManagedAppState.available ||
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
            if (a.id == id) a.copyWith(state: ManagedAppState.installing) else a,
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

const _seedApps = <ManagedApp>[
  ManagedApp(
    id: '1',
    packageName: 'in.cdot.timesheet',
    name: 'Timesheet',
    publisher: 'C-DOT',
    state: ManagedAppState.required,
    iconUrl: '',
    shortDescription: 'Log your daily work hours.',
    longDescription:
        'Record hours, pick cost centres, and sync approvals with your manager automatically.',
    version: '2.3.1',
    sizeBytes: 18 * 1024 * 1024,
    permissions: ['Location', 'Calendar'],
    category: 'Work',
  ),
  ManagedApp(
    id: '2',
    packageName: 'in.cdot.inventory',
    name: 'Inventory',
    publisher: 'C-DOT',
    state: ManagedAppState.available,
    iconUrl: '',
    shortDescription: 'Track equipment across field sites.',
    version: '1.0.9',
    sizeBytes: 24 * 1024 * 1024,
    permissions: ['Camera', 'Storage'],
    category: 'Work',
  ),
  ManagedApp(
    id: '3',
    packageName: 'in.cdot.safety',
    name: 'Safety',
    publisher: 'C-DOT',
    state: ManagedAppState.installed,
    iconUrl: '',
    shortDescription: 'Report hazards and check safety briefings.',
    version: '1.4.2',
    sizeBytes: 12 * 1024 * 1024,
    category: 'Compliance',
  ),
  ManagedApp(
    id: '4',
    packageName: 'in.cdot.training',
    name: 'Training',
    publisher: 'C-DOT',
    state: ManagedAppState.updateAvailable,
    iconUrl: '',
    shortDescription: 'Complete your compliance training modules.',
    version: '3.1.0',
    sizeBytes: 30 * 1024 * 1024,
    category: 'Learning',
  ),
  ManagedApp(
    id: '5',
    packageName: 'in.cdot.fleet',
    name: 'Fleet',
    publisher: 'C-DOT',
    state: ManagedAppState.available,
    iconUrl: '',
    shortDescription: 'Inspect and assign fleet vehicles.',
    version: '0.9.4',
    sizeBytes: 40 * 1024 * 1024,
    category: 'Work',
  ),
];
