import 'dart:convert';
import 'dart:io';

import 'package:cdot_core/cdot_core.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/managed_config_provider.dart';

/// SSO authentication screen that acts as a wrapper/gate before any app
/// can be launched from the launcher.
///
/// Returns a non-null [SsoAuthResult] via [Navigator.pop] on successful
/// authentication. Returns `null` if the user cancels / goes back.
///
/// Shows two separate authentication options:
///   1. **Local credentials** — username/password form validated against
///      MDM-pushed or default credentials.
///   2. **OIDC / Active Directory** — a separate button that launches a
///      browser-based OIDC flow via the configured identity provider.
class SsoAuthScreen extends ConsumerStatefulWidget {
  const SsoAuthScreen({
    super.key,
    required this.targetApp,
    this.organizationName = 'C-DOT',
  });

  /// The app the user is trying to launch — shown in the UI for context.
  final ManagedApp targetApp;

  /// Organization name displayed at the top of the screen.
  final String organizationName;

  @override
  ConsumerState<SsoAuthScreen> createState() => _SsoAuthScreenState();
}

/// Result returned when authentication succeeds.
class SsoAuthResult {
  const SsoAuthResult({
    required this.username,
    required this.authMethod,
    this.accessToken,
    this.idToken,
    this.refreshToken,
    this.tokenExpiry,
  });

  final String username;
  final SsoAuthMethod authMethod;
  final String? accessToken;
  final String? idToken;
  final String? refreshToken;
  final DateTime? tokenExpiry;
}

class _SsoAuthScreenState extends ConsumerState<SsoAuthScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _usernameFocus = FocusNode();
  final _passwordFocus = FocusNode();

  bool _obscurePassword = true;
  bool _submittingLocal = false;
  bool _submittingOidc = false;
  String? _errorText;

  late final AnimationController _shakeController;
  late final Animation<double> _shakeAnimation;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _shakeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _shakeController, curve: Curves.elasticIn),
    );
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _usernameFocus.dispose();
    _passwordFocus.dispose();
    _shakeController.dispose();
    super.dispose();
  }

  bool get _isSubmitting => _submittingLocal || _submittingOidc;

  Future<void> _submitLocal(ManagedLauncherConfig config) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submittingLocal = true;
      _errorText = null;
    });

    // Simulate a brief network round-trip for realism.
    await Future<void>.delayed(const Duration(milliseconds: 600));

    if (!mounted) return;

    // Validate against the configured credentials.
    final username = _usernameController.text.trim();
    final password = _passwordController.text;

    if (username == config.localUsername && password == config.localPassword) {
      Navigator.of(context).pop(
        SsoAuthResult(
          username: username,
          authMethod: SsoAuthMethod.local,
        ),
      );
    } else {
      setState(() {
        _submittingLocal = false;
        _errorText = 'Invalid credentials. Please try again.';
      });
      _shakeController.forward(from: 0);
    }
  }

  /// Authenticates against the OIDC Identity Provider (Keycloak, etc.)
  /// using the Resource Owner Password Credentials (ROPC) grant.
  ///
  /// This sends the username/password from the form directly to the
  /// IdP's token endpoint, which in turn verifies them against the
  /// configured user store (LDAP / Active Directory / local).  This
  /// avoids the browser-redirect flow entirely, which is problematic
  /// in launcher apps due to singleTask / HOME intent conflicts.
  Future<void> _submitOidc(ManagedLauncherConfig config) async {
    if (!config.isOidcConfigured) {
      setState(() {
        _errorText = 'OIDC is not configured. Contact your administrator.';
      });
      return;
    }

    // Require username/password from the form.
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _submittingOidc = true;
      _errorText = null;
    });

    try {
      // Step 1: Fetch the token endpoint from the OIDC discovery URL.
      final tokenEndpoint = await _resolveTokenEndpoint(
        config.oidcDiscoveryUrl,
      );
      if (tokenEndpoint == null) {
        if (!mounted) return;
        setState(() {
          _submittingOidc = false;
          _errorText = 'Could not reach the identity provider.';
        });
        return;
      }

      // Step 2: POST to the token endpoint with grant_type=password.
      final username = _usernameController.text.trim();
      final password = _passwordController.text;

      final client = HttpClient()
        ..badCertificateCallback = (_, __, ___) => true; // dev/self-signed
      final request = await client.postUrl(Uri.parse(tokenEndpoint));
      request.headers.set('Content-Type', 'application/x-www-form-urlencoded');

      final body = Uri(queryParameters: {
        'grant_type': 'password',
        'client_id': config.oidcClientId,
        'username': username,
        'password': password,
        'scope': config.oidcScopes,
      }).query;
      request.write(body);

      final response = await request.close();
      final responseBody = await response.transform(utf8.decoder).join();
      client.close();

      if (!mounted) return;

      if (response.statusCode != 200) {
        // Parse Keycloak error for a user-friendly message.
        String errorMsg = 'Authentication failed.';
        try {
          final errorJson = json.decode(responseBody) as Map<String, dynamic>;
          final desc = errorJson['error_description'] as String?;
          if (desc != null && desc.isNotEmpty) {
            errorMsg = desc;
          }
        } on Exception {
          // Use the generic message.
        }
        setState(() {
          _submittingOidc = false;
          _errorText = errorMsg;
        });
        _shakeController.forward(from: 0);
        return;
      }

      // Step 3: Parse the token response.
      final tokenJson = json.decode(responseBody) as Map<String, dynamic>;
      final accessToken = tokenJson['access_token'] as String?;
      final idToken = tokenJson['id_token'] as String?;
      final refreshToken = tokenJson['refresh_token'] as String?;
      final expiresIn = tokenJson['expires_in'] as int?;

      final displayName = _extractUsernameFromIdToken(idToken) ?? username;

      Navigator.of(context).pop(
        SsoAuthResult(
          username: displayName,
          authMethod: SsoAuthMethod.oidc,
          accessToken: accessToken,
          idToken: idToken,
          refreshToken: refreshToken,
          tokenExpiry: expiresIn != null
              ? DateTime.now().add(Duration(seconds: expiresIn))
              : null,
        ),
      );
    } on Exception catch (e) {
      if (!mounted) return;
      setState(() {
        _submittingOidc = false;
        _errorText = 'Authentication failed: $e';
      });
    }
  }

  /// Fetches the OIDC discovery document and returns the token endpoint.
  Future<String?> _resolveTokenEndpoint(String discoveryUrl) async {
    try {
      final client = HttpClient()
        ..badCertificateCallback = (_, __, ___) => true;
      final request = await client.getUrl(Uri.parse(discoveryUrl));
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      client.close();
      if (response.statusCode != 200) return null;
      final doc = json.decode(body) as Map<String, dynamic>;
      return doc['token_endpoint'] as String?;
    } on Exception {
      return null;
    }
  }

  /// Best-effort extraction of the username from a JWT ID token.
  ///
  /// The ID token is a three-part Base64 string (header.payload.signature).
  /// We decode the payload and look for the `preferred_username` or `sub`
  /// claim.  Returns `null` if decoding fails — the caller should provide
  /// a sensible fallback.
  String? _extractUsernameFromIdToken(String? idToken) {
    if (idToken == null) return null;
    try {
      final parts = idToken.split('.');
      if (parts.length != 3) return null;
      // Normalize Base64 padding.
      final payload = parts[1];
      final normalized = base64Url.normalize(payload);
      final decoded = utf8.decode(base64Url.decode(normalized));
      final claims = Map<String, dynamic>.from(
        const JsonDecoder().convert(decoded) as Map,
      );
      return claims['preferred_username'] as String? ??
          claims['email'] as String? ??
          claims['sub'] as String?;
    } on Exception {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final config = ref.watch(managedConfigProvider);

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        // Let the pop happen naturally — result will be null (= cancelled).
      },
      child: Scaffold(
        backgroundColor: colorScheme.surface,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.xl,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: AnimatedBuilder(
                  animation: _shakeAnimation,
                  builder: (context, child) {
                    final dx = _shakeAnimation.value *
                        10 *
                        ((_shakeController.value * 4).toInt().isEven ? 1 : -1);
                    return Transform.translate(
                      offset: Offset(dx, 0),
                      child: child,
                    );
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // ── Organization branding ──
                      _BrandHeader(
                        organizationName: config.organizationName,
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      // ── Target app context ──
                      _AppInfoChip(app: widget.targetApp),
                      const SizedBox(height: AppSpacing.lg),

                      // ── Local credentials card ──
                      _LocalLoginCard(
                        formKey: _formKey,
                        usernameController: _usernameController,
                        passwordController: _passwordController,
                        usernameFocus: _usernameFocus,
                        passwordFocus: _passwordFocus,
                        obscurePassword: _obscurePassword,
                        submitting: _submittingLocal,
                        disabled: _submittingOidc,
                        errorText: _errorText,
                        onToggleObscure: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                        onSubmit: () => _submitLocal(config),
                      ),

                      // ── OIDC / AD button ──
                      const SizedBox(height: AppSpacing.lg),
                      _OrDivider(),
                      const SizedBox(height: AppSpacing.lg),
                      _OidcSignInButton(
                        submitting: _submittingOidc,
                        disabled: _submittingLocal,
                        isConfigured: config.isOidcConfigured,
                        onPressed: () => _submitOidc(config),
                      ),

                      const SizedBox(height: AppSpacing.xl),

                      // Footer
                      Text(
                        'Managed by ${config.organizationName}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant.withValues(
                            alpha: 0.6,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── "OR" Divider ───────────────────────────────────────────────────────

class _OrDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: Divider(
            color: colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Text(
            'OR',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.5,
                ),
          ),
        ),
        Expanded(
          child: Divider(
            color: colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
      ],
    );
  }
}

// ── OIDC / AD Sign-In Button ───────────────────────────────────────────

class _OidcSignInButton extends StatelessWidget {
  const _OidcSignInButton({
    required this.submitting,
    required this.disabled,
    required this.isConfigured,
    required this.onPressed,
  });

  final bool submitting;
  final bool disabled;
  final bool isConfigured;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 52,
          child: OutlinedButton.icon(
            onPressed: submitting || disabled || !isConfigured
                ? null
                : onPressed,
            icon: submitting
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: colorScheme.primary,
                    ),
                  )
                : Icon(
                    Icons.business_rounded,
                    color: isConfigured
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
                  ),
            label: Text(
              'Sign in with Organization (OIDC / AD)',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: isConfigured && !disabled
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(
                color: isConfigured
                    ? colorScheme.primary.withValues(alpha: 0.5)
                    : colorScheme.outlineVariant.withValues(alpha: 0.3),
                width: 1.5,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: AppRadii.mediumAll,
              ),
              backgroundColor:
                  colorScheme.primary.withValues(alpha: 0.04),
            ),
          ),
        ),
        if (!isConfigured) ...[
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 14,
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'OIDC not configured — contact your administrator',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

// ── Local Login Card ──────────────────────────────────────────────────

class _LocalLoginCard extends StatelessWidget {
  const _LocalLoginCard({
    required this.formKey,
    required this.usernameController,
    required this.passwordController,
    required this.usernameFocus,
    required this.passwordFocus,
    required this.obscurePassword,
    required this.submitting,
    required this.disabled,
    required this.errorText,
    required this.onToggleObscure,
    required this.onSubmit,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController usernameController;
  final TextEditingController passwordController;
  final FocusNode usernameFocus;
  final FocusNode passwordFocus;
  final bool obscurePassword;
  final bool submitting;
  final bool disabled;
  final String? errorText;
  final VoidCallback onToggleObscure;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: AppRadii.cardAll,
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Sign in to continue',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              'Authentication is required to launch apps',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),

            // Username field
            TextFormField(
              controller: usernameController,
              focusNode: usernameFocus,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              enabled: !disabled,
              decoration: InputDecoration(
                labelText: 'Username',
                hintText: 'Enter your username',
                prefixIcon: const Icon(Icons.person_outline_rounded),
                border: OutlineInputBorder(
                  borderRadius: AppRadii.mediumAll,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: AppRadii.mediumAll,
                  borderSide: BorderSide(
                    color: colorScheme.outlineVariant,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: AppRadii.mediumAll,
                  borderSide: BorderSide(
                    color: colorScheme.primary,
                    width: 2,
                  ),
                ),
                filled: true,
                fillColor: colorScheme.surfaceContainerHighest,
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Username is required';
                }
                return null;
              },
              onFieldSubmitted: (_) => passwordFocus.requestFocus(),
            ),
            const SizedBox(height: AppSpacing.md),

            // Password field
            TextFormField(
              controller: passwordController,
              focusNode: passwordFocus,
              obscureText: obscurePassword,
              textInputAction: TextInputAction.done,
              enabled: !disabled,
              decoration: InputDecoration(
                labelText: 'Password',
                hintText: 'Enter your password',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  icon: Icon(
                    obscurePassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                  onPressed: onToggleObscure,
                ),
                border: OutlineInputBorder(
                  borderRadius: AppRadii.mediumAll,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: AppRadii.mediumAll,
                  borderSide: BorderSide(
                    color: colorScheme.outlineVariant,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: AppRadii.mediumAll,
                  borderSide: BorderSide(
                    color: colorScheme.primary,
                    width: 2,
                  ),
                ),
                filled: true,
                fillColor: colorScheme.surfaceContainerHighest,
              ),
              validator: (v) {
                if (v == null || v.isEmpty) {
                  return 'Password is required';
                }
                return null;
              },
              onFieldSubmitted: (_) => onSubmit(),
            ),
            const SizedBox(height: AppSpacing.md),

            // Error message
            if (errorText != null)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: Row(
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: 16,
                      color: colorScheme.error,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        errorText!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Sign in button
            SizedBox(
              height: 48,
              child: FilledButton(
                onPressed: submitting || disabled ? null : onSubmit,
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadii.mediumAll,
                  ),
                  textStyle: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: submitting
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: colorScheme.onPrimary,
                        ),
                      )
                    : const Text('Sign In'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Brand Header ───────────────────────────────────────────────────────

/// Organization branding header with a shield icon and title.
class _BrandHeader extends StatelessWidget {
  const _BrandHeader({required this.organizationName});

  final String organizationName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                colorScheme.primary,
                colorScheme.primary.withValues(alpha: 0.7),
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: colorScheme.primary.withValues(alpha: 0.3),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Icon(
            Icons.shield_outlined,
            size: 32,
            color: colorScheme.onPrimary,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          '$organizationName SSO',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          'Secure single sign-on',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

// ── App Info Chip ──────────────────────────────────────────────────────

/// Small chip showing which app the user is about to launch.
class _AppInfoChip extends StatelessWidget {
  const _AppInfoChip({required this.app});

  final ManagedApp app;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: colorScheme.secondaryContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (app.iconBytes != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.memory(
                app.iconBytes!,
                width: 20,
                height: 20,
                fit: BoxFit.contain,
                gaplessPlayback: true,
              ),
            )
          else
            Icon(
              Icons.apps_rounded,
              size: 20,
              color: colorScheme.onSecondaryContainer,
            ),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              'Launching ${app.name}',
              style: theme.textTheme.labelMedium?.copyWith(
                color: colorScheme.onSecondaryContainer,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
