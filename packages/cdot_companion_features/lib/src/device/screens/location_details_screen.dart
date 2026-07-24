import 'dart:async';

import 'package:cdot_design_system/cdot_design_system.dart';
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
          const SnackBar(content: Text('Could not open a maps app.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open maps: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      appBar: AppAppBar(
        title: 'Geotracking Diagnostics',
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _state == _LocationScreenState.fetching ? null : _fetchLocation,
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    switch (_state) {
      case _LocationScreenState.permissionPending:
        return _buildActionView(
          icon: Icons.location_on_outlined,
          title: 'Location Access Required',
          description: 'CDOT MDM uses location signals to ensure compliance and corporate resource protection.',
          buttonLabel: 'Enable Location',
          onTap: _requestPermission,
        );
      case _LocationScreenState.permissionDenied:
        return _buildActionView(
          icon: Icons.wrong_location,
          title: 'Permission Denied',
          description: 'Location access was denied. Please allow location permissions to use geotracking diagnostics.',
          buttonLabel: 'Retry Permission Request',
          onTap: _requestPermission,
        );
      case _LocationScreenState.permissionDeniedForever:
        return _buildActionView(
          icon: Icons.gpp_bad,
          title: 'Permission Blocked',
          description: 'Location permission is blocked permanently. Please enable it in system app settings.',
          buttonLabel: 'Open App Settings',
          onTap: _locationService.openAppSettings,
        );
      case _LocationScreenState.serviceDisabled:
        return _buildActionView(
          icon: Icons.location_off,
          title: 'GPS Service Disabled',
          description: 'System location services are currently turned off. Please turn them on in your settings.',
          buttonLabel: 'Enable Location Services',
          onTap: _locationService.openLocationSettings,
        );
      case _LocationScreenState.sessionExpired:
        return _buildActionView(
          icon: Icons.lock_clock,
          title: 'Secure Session Expired',
          description: 'Your short-lived DPoP-bound access token (2-minute lifetime) has expired on the EMM server. Re-authenticate to perform a fresh cryptographic handoff.',
          buttonLabel: 'Authenticate & Re-Login',
          onTap: _reauthenticateAndSync,
          accentColor: AppColors.danger,
        );
      case _LocationScreenState.fetching:
        return const AppLoadingView();
      case _LocationScreenState.acquired:
      case _LocationScreenState.locationError:
        return _buildTelemetryPanel();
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

  Widget _buildTelemetryPanel() {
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
                      'Failed to acquire location: ${_errorMessage ?? "Unknown error"}',
                      style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.danger),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        AppSectionHeader(label: 'GPS Coordinates'),
        AppCard(
          child: Column(
            children: [
              AppListTile(
                title: 'Latitude',
                subtitle: geo != null ? '${geo.latitude}' : '—',
                leading: const Icon(Icons.explore),
              ),
              AppListTile(
                title: 'Longitude',
                subtitle: geo != null ? '${geo.longitude}' : '—',
                leading: const Icon(Icons.explore_outlined),
              ),
              // Accuracy is a diagnostic metric — debug builds only.
              if (debugMode)
                AppListTile(
                  title: 'Accuracy',
                  subtitle: geo != null ? '${geo.accuracy?.toStringAsFixed(1)} meters' : '—',
                  leading: const Icon(Icons.gps_fixed),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppSectionHeader(label: 'Altitude & Speed'),
        AppCard(
          child: Column(
            children: [
              AppListTile(
                title: 'Altitude',
                subtitle: geo != null ? '${geo.altitude?.toStringAsFixed(1)} meters' : '—',
                leading: const Icon(Icons.height),
              ),
              AppListTile(
                title: 'Speed',
                subtitle: geo != null ? '${geo.speed?.toStringAsFixed(1)} m/s' : '—',
                leading: const Icon(Icons.speed),
              ),
            ],
          ),
        ),
        if (geo != null) ...[
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: AppListTile(
              title: 'View in Maps',
              subtitle: 'Open these coordinates in your maps app',
              leading: const Icon(Icons.map_outlined),
              trailing: const Icon(Icons.open_in_new),
              onTap: () => _openInMaps(geo),
            ),
          ),
        ],
        if (geo?.reversedAddress != null) ...[
          const SizedBox(height: AppSpacing.md),
          AppSectionHeader(label: 'Geocoded Address'),
          AppCard(
            child: AppListTile(
              title: 'Resolved Address',
              subtitle: geo!.reversedAddress!,
              leading: const Icon(Icons.home_outlined),
            ),
          ),
        ],
      ],
    );
  }
}
