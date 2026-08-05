import 'dart:async';

import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../common/spoof_presentation.dart';
import '../../common/widgets/dossier.dart';
import '../config/app_config.dart';
import '../config/constants.dart';
import '../models/geo_payload.dart';
import '../services/location_service.dart';
import '../services/location_spoof_detector.dart';
import '../services/payload_service.dart';
import '../state/device_providers.dart';

enum _LocationScreenState {
  permissionPending,
  permissionDenied,
  permissionDeniedForever,
  serviceDisabled,
  fetching,
  acquired,
  locationError,
  sessionExpired,

  /// A fix arrived but the spoof detector refused it. No coordinates are shown
  /// and none are posted — showing them would be presenting a fake location as
  /// this device's location.
  spoofBlocked,
}

class LocationDetailsScreen extends ConsumerStatefulWidget {
  const LocationDetailsScreen({super.key});

  @override
  ConsumerState<LocationDetailsScreen> createState() =>
      _LocationDetailsScreenState();
}

class _LocationDetailsScreenState extends ConsumerState<LocationDetailsScreen>
    with WidgetsBindingObserver {
  late LocationService _locationService = LocationService();

  _LocationScreenState _state = _LocationScreenState.permissionPending;
  GeoData? _lastGeoData;

  /// Last permission read, kept so the posted payload can say which grant the
  /// fix was taken under instead of assuming the background one.
  LocationPermissionStatus _permissionStatus =
      LocationPermissionStatus.notDetermined;

  /// Verdict for the most recent fix — kept even when that fix was refused, so
  /// the blocked screen can explain itself.
  SpoofReport? _spoofReport;
  String? _errorMessage;
  bool _isRefreshing = false;
  bool _autoRefreshEnabled = true;
  Timer? _refreshTimer;
  AppConfig? _config;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadConfigAndInit();
  }

  Future<void> _loadConfigAndInit() async {
    final conf = await ref.read(mdmConfigProvider.future);
    _config = conf;
    _autoRefreshEnabled = conf.autoRefreshEnabled;
    // Rebuilt from config so the EMM's extra spoofing packages are watched.
    _locationService =
        LocationService(extraSpoofPackages: conf.spoofAppPackages);
    await _checkPermissionAndFetch();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cancelTimer();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _cancelTimer();
    } else if (state == AppLifecycleState.resumed) {
      // Android 11+ answers the background-location request in Settings, not in
      // a dialog, so returning to the app is the only moment we learn the user
      // upgraded the grant.
      unawaited(_refreshPermissionStatus());
      if (_autoRefreshEnabled && _state == _LocationScreenState.acquired) {
        _startTimer();
      }
    }
  }

  void _startTimer() {
    _cancelTimer();
    final interval = _config?.pollingInterval ?? const Duration(seconds: 30);
    _refreshTimer = Timer.periodic(
      interval,
      (_) => _fetchLocation(),
    );
  }

  void _cancelTimer() {
    _refreshTimer?.cancel();
    _refreshTimer = null;
  }

  Future<void> _checkPermissionAndFetch() async {
    final status = await _locationService.checkStatus();
    _applyPermissionStatus(status);
    if (status.canAttemptFix) {
      await _fetchLocation();
    }
  }

  /// Re-reads the permission without asking for anything or forcing a fix.
  Future<void> _refreshPermissionStatus() async {
    final status = await _locationService.checkStatus();
    if (!mounted || status == _permissionStatus) return;
    _applyPermissionStatus(status);
  }

  Future<void> _requestPermission() async {
    final status = await _locationService.requestPermission();
    _applyPermissionStatus(status);
    if (status.canAttemptFix) {
      await _fetchLocation();
    }
  }

  void _applyPermissionStatus(LocationPermissionStatus status) {
    setState(() {
      _permissionStatus = status;
      switch (status) {
        case LocationPermissionStatus.notDetermined:
          _state = _LocationScreenState.permissionPending;
          break;
        // Foreground-only is not an error on this screen — the user is looking
        // at it, which is precisely when that grant works. What it costs is
        // reboot-survival for the background service, and that is reported on
        // the wire rather than said here.
        case LocationPermissionStatus.granted:
        case LocationPermissionStatus.grantedForegroundOnly:
          if (_state != _LocationScreenState.acquired &&
              _state != _LocationScreenState.fetching &&
              _state != _LocationScreenState.locationError &&
              _state != _LocationScreenState.sessionExpired) {
            _state = _LocationScreenState.fetching;
          }
          break;
        case LocationPermissionStatus.denied:
          _state = _LocationScreenState.permissionDenied;
          break;
        case LocationPermissionStatus.deniedForever:
          _state = _LocationScreenState.permissionDeniedForever;
          break;
        case LocationPermissionStatus.serviceDisabled:
          _state = _LocationScreenState.serviceDisabled;
          break;
        case LocationPermissionStatus.spoofDetected:
          // Only ever set by rejecting a fix, never returned by a status check.
          _state = _LocationScreenState.spoofBlocked;
          break;
      }
    });
  }

  Future<void> _fetchLocation() async {
    if (_isRefreshing) return;
    setState(() {
      _isRefreshing = true;
      if (_state != _LocationScreenState.acquired &&
          _state != _LocationScreenState.sessionExpired &&
          _state != _LocationScreenState.spoofBlocked) {
        _state = _LocationScreenState.fetching;
      }
    });

    try {
      final geo = await _locationService.getCurrentPosition(
        timeout: const Duration(seconds: AppConstants.locationTimeoutSec),
        enableGeocoding: _config?.enableGeocoding ?? false,
      );

      final report = geo.spoofReport;
      final strict = _config?.strictSpoofBlocking ?? false;

      // A refused fix is dropped here, before it can be displayed, cached as
      // `_lastGeoData`, opened in Maps, or posted as a genuine position. The
      // telemetry still goes out — with the evidence and no coordinates.
      if (report != null && report.blocked(strict: strict)) {
        _cancelTimer();
        setState(() {
          _spoofReport = report;
          _lastGeoData = null;
          _errorMessage = null;
          _state = _LocationScreenState.spoofBlocked;
        });
        await _postSpoofAlert(report);
        return;
      }

      setState(() {
        _lastGeoData = geo;
        _spoofReport = report;
        _errorMessage = null;
      });

      // Post the telemetry with secure DPoP binding
      await _postPayload(geo);
    } catch (e) {
      setState(() {
        _isRefreshing = false;
        _errorMessage = e.toString();
        if (_lastGeoData == null) {
          _state = _LocationScreenState.locationError;
        }
      });
    }
  }

  Future<void> _postPayload(GeoData geo) async {
    try {
      final payloadService = PayloadService(_config ?? AppConfig.defaults());
      // Only reached with a fix in hand, so one of the two grants is held —
      // which one is what the backend needs to know, since only the background
      // grant means this device will still be reporting after a reboot.
      final payload = payloadService.buildPayload(
        geo: geo,
        locationStatus: _permissionStatus,
      );

      final result = await payloadService.post(payload);

      if (result == PostResult.unauthorized) {
        _cancelTimer();
        setState(() {
          _state = _LocationScreenState.sessionExpired;
          _isRefreshing = false;
        });
      } else {
        setState(() {
          _state = _LocationScreenState.acquired;
          _isRefreshing = false;
        });

        if (_autoRefreshEnabled && _refreshTimer == null) {
          _startTimer();
        }
      }
    } catch (e) {
      setState(() {
        _isRefreshing = false;
        _errorMessage = 'POST Telemetry error: $e';
        if (_lastGeoData == null) {
          _state = _LocationScreenState.locationError;
        }
      });
    }
  }

  /// Reports the refusal itself. The device stays accounted for — the backend
  /// sees `locationStatus: spoof_detected` plus the evidence, which is a
  /// stronger statement than silence and cannot be produced by simply turning
  /// location off.
  Future<void> _postSpoofAlert(SpoofReport report) async {
    try {
      final payloadService = PayloadService(_config ?? AppConfig.defaults());
      final payload = payloadService.buildPayload(
        geo: null,
        locationStatus: LocationPermissionStatus.spoofDetected,
        spoofReport: report,
      );
      await payloadService.post(payload);
    } catch (e) {
      debugPrint('[Location] spoof alert post failed: $e');
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  String _bodyOrUnknown(String? value, AppLocalizations l10n) =>
      value ?? l10n.locationUnknownError;

  void _reauthenticateAndSync() {
    PayloadService.resetSession();
    _fetchLocation();
  }

  /// Opens the current fix in the device's default maps app (Google Maps on
  /// Android, Apple Maps on iOS), falling back to a browser.
  Future<void> _openInMaps(GeoData geo) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1'
      '&query=${geo.latitude},${geo.longitude}',
    );
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.locationMapsUnavailable)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.locationMapsError('$e'))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppScaffold(
      appBar: AppAppBar(
        title: l10n.locationTitle,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: l10n.actionRefresh,
            onPressed:
                _state == _LocationScreenState.fetching ? null : _fetchLocation,
          ),
        ],
      ),
      body: _buildBody(l10n),
    );
  }

  Widget _buildBody(AppLocalizations l10n) {
    switch (_state) {
      case _LocationScreenState.permissionPending:
        return _buildActionView(
          icon: Icons.location_on_outlined,
          title: l10n.locationPermissionRequiredTitle,
          description: l10n.locationPermissionRequiredBody,
          buttonLabel: l10n.locationPermissionRequiredAction,
          onTap: _requestPermission,
        );
      case _LocationScreenState.permissionDenied:
        return _buildActionView(
          icon: Icons.wrong_location_rounded,
          title: l10n.locationPermissionDeniedTitle,
          description: l10n.locationPermissionDeniedBody,
          buttonLabel: l10n.locationPermissionDeniedAction,
          onTap: _requestPermission,
          tone: AppStatusTone.warning,
        );
      case _LocationScreenState.permissionDeniedForever:
        return _buildActionView(
          icon: Icons.gpp_bad_rounded,
          title: l10n.locationPermissionBlockedTitle,
          description: l10n.locationPermissionBlockedBody,
          buttonLabel: l10n.locationPermissionBlockedAction,
          onTap: _locationService.openAppSettings,
          tone: AppStatusTone.warning,
        );
      case _LocationScreenState.serviceDisabled:
        return _buildActionView(
          icon: Icons.location_off_rounded,
          title: l10n.locationServiceDisabledTitle,
          description: l10n.locationServiceDisabledBody,
          buttonLabel: l10n.locationServiceDisabledAction,
          onTap: _locationService.openLocationSettings,
          tone: AppStatusTone.warning,
        );
      case _LocationScreenState.sessionExpired:
        return _buildActionView(
          icon: Icons.lock_clock_rounded,
          title: l10n.locationSessionExpiredTitle,
          description: l10n.locationSessionExpiredBody,
          buttonLabel: l10n.locationSessionExpiredAction,
          onTap: _reauthenticateAndSync,
          tone: AppStatusTone.danger,
        );
      case _LocationScreenState.spoofBlocked:
        return _buildSpoofBlockedView(l10n);
      case _LocationScreenState.fetching:
        return const AppLoadingView();
      case _LocationScreenState.acquired:
      case _LocationScreenState.locationError:
        return _buildTelemetryPanel(l10n);
    }
  }

  /// The same framing the loading, empty and error states use, so a location
  /// permission prompt does not arrive looking like a different product. It
  /// used to be a bare 64dp icon over a raw [ElevatedButton], centred without a
  /// measure and unable to scroll.
  Widget _buildActionView({
    required IconData icon,
    required String title,
    required String description,
    required String buttonLabel,
    required VoidCallback onTap,
    AppStatusTone tone = AppStatusTone.info,
  }) {
    return AppPageState(
      icon: icon,
      title: title,
      message: description,
      tone: tone,
      actionLabel: buttonLabel,
      onAction: onTap,
    );
  }

  /// The refusal, stated plainly, with the evidence under it.
  ///
  /// No coordinates appear anywhere on this screen while it is showing — the
  /// point of blocking a spoofed fix is that the app does not repeat it back as
  /// though it were true.
  Widget _buildSpoofBlockedView(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final report = _spoofReport;
    final reasons = report == null
        ? const <String>[]
        : SpoofPresentation.reasons(l10n, report);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        const SizedBox(height: AppSpacing.lg),
        const Icon(Icons.gpp_bad, size: 64, color: AppColors.danger),
        const SizedBox(height: AppSpacing.md),
        Text(
          l10n.locationSpoofBlockedTitle,
          style: theme.textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          l10n.locationSpoofBlockedBody,
          style: theme.textTheme.bodyMedium,
          textAlign: TextAlign.center,
        ),
        if (reasons.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          _SpoofReasonList(
            heading: l10n.locationSpoofSignalsHeader,
            reasons: reasons,
            tone: DossierTone.danger,
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        ElevatedButton(
          onPressed: _locationService.openLocationSettings,
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
          child: Text(l10n.locationSpoofBlockedAction),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextButton(
          onPressed: _isRefreshing ? null : _fetchLocation,
          child: Text(l10n.locationSpoofBlockedRetry),
        ),
      ],
    );
  }

  Widget _buildTelemetryPanel(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final geo = _lastGeoData;
    final debugMode = _config?.debugMode ?? false;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        if (_state == _LocationScreenState.locationError) ...[
          AppCard(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  const Icon(Icons.error_outline, color: AppColors.danger),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      l10n.locationFetchFailed(
                        _bodyOrUnknown(_errorMessage, l10n),
                      ),
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: AppColors.danger),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        // Sits above the coordinates, because it changes how they should be
        // read. Only `medium` reaches here — `high` never renders this panel.
        if (SpoofPresentation.isUserVisible(_spoofReport)) ...[
          _SpoofWarningCard(
            report: _spoofReport!,
            showPackages: debugMode,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        // SpecList/SectionRule, not AppCard+AppListTile — these are readings,
        // and every other Device screen speaks the same dossier vocabulary
        // for readings. A plain leading Icon() with no tint tile was the one
        // place in the Device tab that didn't.
        SectionRule(index: 1, label: l10n.locationSectionCoordinates),
        SpecList(
          items: [
            Spec(
              l10n.locationLatitude,
              geo != null ? '${geo.latitude}' : l10n.valueNone,
              mono: geo != null,
            ),
            Spec(
              l10n.locationLongitude,
              geo != null ? '${geo.longitude}' : l10n.valueNone,
              mono: geo != null,
            ),
            // Accuracy is a diagnostic metric — debug builds only.
            if (debugMode)
              Spec(
                l10n.locationAccuracy,
                geo != null
                    ? l10n.unitMeters(
                        geo.accuracy?.toStringAsFixed(1) ?? l10n.valueNone,
                      )
                    : l10n.valueNone,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        SectionRule(index: 2, label: l10n.locationSectionAltitudeSpeed),
        SpecList(
          items: [
            Spec(
              l10n.locationAltitude,
              geo != null
                  ? l10n.unitMeters(
                      geo.altitude?.toStringAsFixed(1) ?? l10n.valueNone,
                    )
                  : l10n.valueNone,
            ),
            Spec(
              l10n.locationSpeed,
              geo != null
                  ? l10n.unitMetersPerSecond(
                      geo.speed?.toStringAsFixed(1) ?? l10n.valueNone,
                    )
                  : l10n.valueNone,
            ),
          ],
        ),
        if (geo != null) ...[
          const SizedBox(height: AppSpacing.lg),
          DossierGroup(
            children: [
              DossierNavRow(
                icon: Icons.map_outlined,
                title: l10n.locationViewInMaps,
                subtitle: l10n.locationViewInMapsSubtitle,
                onTap: () => _openInMaps(geo),
              ),
            ],
          ),
        ],
        if (geo?.reversedAddress != null) ...[
          const SizedBox(height: AppSpacing.lg),
          SectionRule(index: 3, label: l10n.locationSectionGeocoded),
          SpecList(
            items: [Spec(l10n.locationResolvedAddress, geo!.reversedAddress!)],
          ),
        ],
      ],
    );
  }
}

/// Warning shown above a fix that is being reported but should not be trusted
/// without question — spoofing software is present, though nothing says it was
/// used for *this* reading. A refused fix never renders this; it gets the whole
/// screen instead.
class _SpoofWarningCard extends StatelessWidget {
  const _SpoofWarningCard({required this.report, this.showPackages = false});

  final SpoofReport report;

  /// Debug builds also list the offending package names, which are diagnostics
  /// rather than something a reader can act on.
  final bool showPackages;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final tone = SpoofPresentation.tone(report.confidence);
    final p = dossierPalette(context, tone);
    final reasons = SpoofPresentation.reasons(l10n, report);
    final packages = [...report.spoofAppsFound, ...report.mockLocationApps];

    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        decoration: BoxDecoration(
          color: p.tint,
          borderRadius: AppRadii.cardAll,
          border: Border.all(color: p.fg.withValues(alpha: 0.35)),
        ),
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.gpp_bad, color: p.fg),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.locationSpoofWarningTitle,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.locationSpoofWarningDetail,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (reasons.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              _SpoofReasonList(
                heading: l10n.locationSpoofSignalsHeader,
                reasons: reasons,
                tone: tone,
              ),
            ],
            if (showPackages && packages.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                packages.join('\n'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The evidence, one plain-language line per signal that fired.
class _SpoofReasonList extends StatelessWidget {
  const _SpoofReasonList({
    required this.heading,
    required this.reasons,
    required this.tone,
  });

  final String heading;
  final List<String> reasons;
  final DossierTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = dossierPalette(context, tone);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          heading.toUpperCase(),
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        for (final reason in reasons)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  // Decorative: the text beside it already carries the meaning.
                  child: ExcludeSemantics(
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: p.fg,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    reason,
                    style: theme.textTheme.bodySmall?.copyWith(height: 1.35),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
