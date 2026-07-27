import 'dart:async';

import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_config.dart';
import '../config/constants.dart';
import '../models/geo_payload.dart';
import '../services/location_service.dart';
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
}

class LocationDetailsScreen extends ConsumerStatefulWidget {
  const LocationDetailsScreen({super.key});

  @override
  ConsumerState<LocationDetailsScreen> createState() => _LocationDetailsScreenState();
}

class _LocationDetailsScreenState extends ConsumerState<LocationDetailsScreen>
    with WidgetsBindingObserver {
  final LocationService _locationService = LocationService();

  _LocationScreenState _state = _LocationScreenState.permissionPending;
  GeoData? _lastGeoData;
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
      if (_autoRefreshEnabled &&
          _state == _LocationScreenState.acquired) {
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
    if (status == LocationPermissionStatus.granted) {
      await _fetchLocation();
    }
  }

  Future<void> _requestPermission() async {
    final status = await _locationService.requestPermission();
    _applyPermissionStatus(status);
    if (status == LocationPermissionStatus.granted) {
      await _fetchLocation();
    }
  }

  void _applyPermissionStatus(LocationPermissionStatus status) {
    setState(() {
      switch (status) {
        case LocationPermissionStatus.notDetermined:
          _state = _LocationScreenState.permissionPending;
          break;
        case LocationPermissionStatus.granted:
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
      }
    });
  }

  Future<void> _fetchLocation() async {
    if (_isRefreshing) return;
    setState(() {
      _isRefreshing = true;
      if (_state != _LocationScreenState.acquired && _state != _LocationScreenState.sessionExpired) {
        _state = _LocationScreenState.fetching;
      }
    });

    try {
      final geo = await _locationService.getCurrentPosition(
        timeout: const Duration(seconds: AppConstants.locationTimeoutSec),
        enableGeocoding: _config?.enableGeocoding ?? false,
      );

      setState(() {
        _lastGeoData = geo;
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
      // Only reached with a fix in hand, so the permission is granted.
      final payload = payloadService.buildPayload(
        geo: geo,
        locationStatus: LocationPermissionStatus.granted,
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
            onPressed: _state == _LocationScreenState.fetching ? null : _fetchLocation,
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
          icon: Icons.wrong_location,
          title: l10n.locationPermissionDeniedTitle,
          description: l10n.locationPermissionDeniedBody,
          buttonLabel: l10n.locationPermissionDeniedAction,
          onTap: _requestPermission,
        );
      case _LocationScreenState.permissionDeniedForever:
        return _buildActionView(
          icon: Icons.gpp_bad,
          title: l10n.locationPermissionBlockedTitle,
          description: l10n.locationPermissionBlockedBody,
          buttonLabel: l10n.locationPermissionBlockedAction,
          onTap: _locationService.openAppSettings,
        );
      case _LocationScreenState.serviceDisabled:
        return _buildActionView(
          icon: Icons.location_off,
          title: l10n.locationServiceDisabledTitle,
          description: l10n.locationServiceDisabledBody,
          buttonLabel: l10n.locationServiceDisabledAction,
          onTap: _locationService.openLocationSettings,
        );
      case _LocationScreenState.sessionExpired:
        return _buildActionView(
          icon: Icons.lock_clock,
          title: l10n.locationSessionExpiredTitle,
          description: l10n.locationSessionExpiredBody,
          buttonLabel: l10n.locationSessionExpiredAction,
          onTap: _reauthenticateAndSync,
          accentColor: AppColors.danger,
        );
      case _LocationScreenState.fetching:
        return const AppLoadingView();
      case _LocationScreenState.acquired:
      case _LocationScreenState.locationError:
        return _buildTelemetryPanel(l10n);
    }
  }

  Widget _buildActionView({
    required IconData icon,
    required String title,
    required String description,
    required String buttonLabel,
    required VoidCallback onTap,
    Color? accentColor,
  }) {
    final theme = Theme.of(context);
    final primaryColor = accentColor ?? theme.colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 64, color: primaryColor),
            const SizedBox(height: AppSpacing.md),
            Text(title, style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.sm),
            Text(description, style: theme.textTheme.bodyMedium, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.xl),
            ElevatedButton(
              onPressed: onTap,
              style: accentColor != null
                  ? ElevatedButton.styleFrom(backgroundColor: accentColor)
                  : null,
              child: Text(buttonLabel),
            ),
          ],
        ),
      ),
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
                      style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.danger),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        AppSectionHeader(label: l10n.locationSectionCoordinates),
        AppCard(
          child: Column(
            children: [
              AppListTile(
                title: l10n.locationLatitude,
                subtitle: geo != null ? '${geo.latitude}' : l10n.valueNone,
                leading: const Icon(Icons.explore),
              ),
              AppListTile(
                title: l10n.locationLongitude,
                subtitle: geo != null ? '${geo.longitude}' : l10n.valueNone,
                leading: const Icon(Icons.explore_outlined),
              ),
              // Accuracy is a diagnostic metric — debug builds only.
              if (debugMode)
                AppListTile(
                  title: l10n.locationAccuracy,
                  subtitle: geo != null
                      ? l10n.unitMeters(
                          geo.accuracy?.toStringAsFixed(1) ?? l10n.valueNone,
                        )
                      : l10n.valueNone,
                  leading: const Icon(Icons.gps_fixed),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppSectionHeader(label: l10n.locationSectionAltitudeSpeed),
        AppCard(
          child: Column(
            children: [
              AppListTile(
                title: l10n.locationAltitude,
                subtitle: geo != null
                    ? l10n.unitMeters(
                        geo.altitude?.toStringAsFixed(1) ?? l10n.valueNone,
                      )
                    : l10n.valueNone,
                leading: const Icon(Icons.height),
              ),
              AppListTile(
                title: l10n.locationSpeed,
                subtitle: geo != null
                    ? l10n.unitMetersPerSecond(
                        geo.speed?.toStringAsFixed(1) ?? l10n.valueNone,
                      )
                    : l10n.valueNone,
                leading: const Icon(Icons.speed),
              ),
            ],
          ),
        ),
        if (geo != null) ...[
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: AppListTile(
              title: l10n.locationViewInMaps,
              subtitle: l10n.locationViewInMapsSubtitle,
              leading: const Icon(Icons.map_outlined),
              trailing: const Icon(Icons.open_in_new),
              onTap: () => _openInMaps(geo),
            ),
          ),
        ],
        if (geo?.reversedAddress != null) ...[
          const SizedBox(height: AppSpacing.md),
          AppSectionHeader(label: l10n.locationSectionGeocoded),
          AppCard(
            child: AppListTile(
              title: l10n.locationResolvedAddress,
              subtitle: geo!.reversedAddress!,
              leading: const Icon(Icons.home_outlined),
            ),
          ),
        ],
      ],
    );
  }
}
