/// Build-time feature flags.
///
/// These are read via `String.fromEnvironment` so they can be flipped with
/// `--dart-define` at build time without code changes. Defaults are conservative
/// (real integrations disabled, mock surfaces exposed) so the UI scaffold runs
/// standalone during development.
abstract final class FeatureFlags {
  static const useMockControllers = bool.fromEnvironment(
    'CDOT_USE_MOCKS',
    defaultValue: true,
  );

  static const enableAmapiIntegration = bool.fromEnvironment(
    'CDOT_ENABLE_AMAPI',
    defaultValue: false,
  );

  static const enableDiagnosticsLogging = bool.fromEnvironment(
    'CDOT_ENABLE_DIAGNOSTICS',
    defaultValue: true,
  );

  static const showDesignSystemGallery = bool.fromEnvironment(
    'CDOT_SHOW_GALLERY',
    defaultValue: true,
  );
}
