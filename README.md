# CDOT UMDM

Flutter UI scaffolding for the **CDOT Unified Mobile Device Management** end-user companion app.

This repo is a **UI-only** layer: no MDM/AMAPI integration, no platform channels,
no real enrollment. Every data source is a mock. The goal is a production-quality
design system + screen set that a platform team can later wire to real services.

## Layout

```
main_umdm/
├── melos.yaml              # monorepo config
├── pubspec.yaml            # workspace root
├── analysis_options.yaml   # strict lints (errors, not hints)
├── packages/
│   ├── cdot_core/                # pure-Dart models, enums, constants, failures
│   ├── cdot_design_system/       # tokens, theme, ~15 reusable widgets
│   ├── cdot_launcher/            # standalone-buildable launcher UI
│   └── cdot_companion_features/  # enrollment, home, catalog, device,
│                                 #   messages, support, settings
└── apps/
    ├── cdot_mdm_app/        # full companion app binary
    └── cdot_launcher_app/   # launcher-only binary (ships without companion)
```

### Package boundaries

- `cdot_core` — **pure Dart**. Zero Flutter dependencies. Other packages depend
  on it; it depends on nothing internal.
- `cdot_design_system` — depends only on `cdot_core`. Owns tokens, themes, and
  all reusable widgets. Feature code MUST NOT use raw Material widgets directly.
- `cdot_launcher` — depends on `cdot_core` + `cdot_design_system` only. Exposes
  an abstract `LauncherController`; ships a `MockLauncherController` for demos.
  Has its own `main_standalone.dart` entry so the app-store build can be
  produced without the companion feature tree.
- `cdot_companion_features` — depends on `cdot_core` + `cdot_design_system`.
  Every feature is a folder with screens + providers + mock data. **Does not**
  depend on the launcher.

The apps compose packages; they contain no business logic of their own beyond
routing and the `MaterialApp` shell.

## Prerequisites

- Flutter **≥ 3.22** (Dart ≥ 3.4)
- Melos **^6.2** — `dart pub global activate melos`

## Getting started

```bash
# From the repo root
melos bootstrap          # resolves all package + app dependencies
melos run gen_l10n       # generates AppLocalizations for cdot_mdm_app
melos run analyze        # strict lint pass across the monorepo
melos run test           # runs tests in every package
melos run format         # dart format --set-exit-if-changed
```

## Running the apps

```bash
# Full companion app
cd apps/cdot_mdm_app
flutter run

# Standalone launcher (no companion features compiled in)
cd apps/cdot_launcher_app
flutter run
```

Both apps respect system theme (light/dark) and system locale, with manual
overrides available in Settings. Supported locales: English, Hindi, Telugu.

## Android launcher behavior

`apps/cdot_launcher_app` is a real Android home-screen app:

- Its `MainActivity` registers the `CATEGORY_HOME` + `CATEGORY_DEFAULT` intent
  filter, so Android offers it in the "Choose home app" picker.
- The `<queries>` block declares visibility of other apps' `CATEGORY_LAUNCHER`
  activities — required on Android 11+ to enumerate installed apps.
- `ACCESS_NETWORK_STATE` + `ACCESS_WIFI_STATE` permissions let the status bar
  show real Wi-Fi state. Battery needs no permission.

The Kotlin side (`MainActivity.kt`) hosts a single `MethodChannel`
(`cdot.launcher/platform`) exposing `listLaunchableApps`, `launchApp`,
`getBatteryPercent`, `getWifiConnected`, `getDeviceLabel`, and
`openAppSettings`. The Dart bridge lives at
`packages/cdot_launcher/lib/src/controller/android_launcher_controller.dart`
and is selected automatically by `launcherControllerProvider` when
`Platform.isAndroid` is true. Everywhere else (tests, desktop, web) the mock
is used.

### Setting it as the default launcher

1. Install the app on a real device or emulator: `flutter run` from
   `apps/cdot_launcher_app`.
2. Press the Home button — Android shows a chooser.
3. Pick **CDOT Launcher**, tap **Always**.
4. To go back to the stock launcher: Settings → Apps → Default apps →
   Home app.

### Kiosk (lock-task) mode

Tap **Enter kiosk** in the launcher's bottom bar to pin the device to the
launcher. Without device-owner provisioning Android treats this as "Screen
pinning", which means:

- The first tap shows a one-time system confirmation dialog.
- While pinned: Home, Recent-apps, and Back all stay inside the launcher.
- The user can still escape by holding Back + Overview together (system
  behavior we can't suppress without device-owner).

On some phones you need to enable **Settings → Security → App pinning**
(or "Screen pinning") first — if `enterKiosk` returns false, a snackbar
surfaces this. Exit via **Admin exit** (default passcode `12345678`) — the
correct passcode both clears kiosk state and calls `stopLockTask`.

### Not in Layer 2

- No device-owner provisioning. Truly unbreakable kiosk (including hiding
  the unpin gesture) requires `dpm set-device-owner` on a factory-reset
  device and a `DeviceAdminReceiver` — adjacent to the AMAPI work that is
  deliberately out of scope for this repo.
- No SSID readout (would require runtime location permission).
- No broadcast listeners for battery/network changes — we poll every 20s.
  Good enough for a status bar; upgrade to a `BroadcastReceiver` if you want
  instant updates.

## Design system

The design system is intentionally restrained — government/enterprise tone, no
gradients, no neon, no trend-chasing.

- **Colors** — `AppColors` in `packages/cdot_design_system/lib/src/tokens/`.
  Brand blue `#1F4E79`, semantic success/warning/danger/info tokens, neutral
  surfaces. All pairs verified ≥ 4.5:1 (see `test/accessibility_test.dart`).
- **Spacing** — `AppSpacing` on a 4pt grid (`xxs` 2 → `giant` 48). `minTouchTarget` is 48dp.
- **Radii** — `AppRadii` (`small` 4, `medium` 8, `card` 12, `modal` 16, `large` 24).
- **Typography** — `AppTypography` uses Inter via `google_fonts`, with fixed
  sizes (`displayLarge` 32sp down to `labelSmall` 12sp).
- **Motion** — `AppMotion` (150ms/250ms/400ms, `easeOutCubic`). All animations
  respect `MediaQuery.disableAnimations`.

Widgets live in `packages/cdot_design_system/lib/src/widgets/`. Use them, don't
reach for `ElevatedButton` or `Card` directly.

## State management

- **Riverpod 2.x** (`flutter_riverpod`). No `setState` in feature code.
- Feature providers live beside their screens. Cross-feature providers
  (`enrollmentCompleteProvider`, `kioskModeProvider`, `themeModeProvider`,
  `localeProvider`) live in `apps/cdot_mdm_app/lib/providers/` or the
  design-system/companion barrels.

## Routing

`apps/cdot_mdm_app/lib/router/app_router.dart` uses `go_router` with a
`StatefulShellRoute.indexedStack` for the five main tabs (Home / Apps /
Messages / Support / Settings). Enrollment is a pre-shell flow; the launcher
is rooted on a separate navigator so kiosk back-gestures can't escape.

`RouteNames` in `cdot_core` is the single source of truth for paths.

## Accessibility

Targeting WCAG 2.2 AA.

- 4.5:1 contrast on all text (tested).
- 48×48dp minimum touch targets (`MinimumTouchTarget` wrapper).
- Every interactive widget has a `Semantics` label; state changes announce via
  `SemanticsService.announce`.
- Focus rings rendered by `FocusRing` (2dp outline at 3:1 contrast).
- Text scales up to 200% (`textScaler.clamp(maxScaleFactor: 2.0)`).
- Motion is reduced when `MediaQuery.disableAnimations` is true.

## Adding a new screen

1. Pick the package: feature screens go in `cdot_companion_features`, launcher
   screens in `cdot_launcher`.
2. Create `lib/src/features/<feature>/<screen_name>_screen.dart`.
3. Use `AppScaffold` + `AppAppBar`, never raw `Scaffold` / `AppBar`.
4. State with a Riverpod provider in `lib/src/features/<feature>/providers/`.
   Mock data only — real services land later.
5. Add the route constant to `cdot_core/lib/src/constants/route_names.dart`
   and register it in `apps/cdot_mdm_app/lib/router/app_router.dart`.
6. Export the screen from the package barrel (`lib/<package>.dart`).
7. Add a widget test in the package's `test/` folder.

## What this repo is *not*

- Not a real MDM agent. No AMAPI, DevicePolicyManager, Knox, or platform
  channels. `DeviceMode` and `ComplianceCheck` are UI state, not enforcement.
- Not a backend client. Every provider returns mock data after a short delay.
- Not a launcher binary for production — the standalone build is a demo
  harness to prove the package is decoupled.

## License

Internal. Not for external distribution.
