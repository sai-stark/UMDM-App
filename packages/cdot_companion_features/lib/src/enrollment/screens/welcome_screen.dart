import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../device/services/payload_service.dart';
import '../../device/state/device_providers.dart';

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({
    super.key,
    required this.onGetStarted,
    required this.onSignIn,
    this.onPrivacyPolicy,
  });

  final VoidCallback onGetStarted;
  final VoidCallback onSignIn;
  final VoidCallback? onPrivacyPolicy;

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  
  String? _usernameError;
  String? _passwordError;
  String? _generalError;
  bool _isLoading = false;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    setState(() {
      _usernameError = null;
      _passwordError = null;
      _generalError = null;
    });

    final username = _usernameController.text.trim();
    final password = _passwordController.text;

    // ── Client-side validation ──────────────────────────────────────────
    bool hasErrors = false;
    if (username.isEmpty) {
      setState(() => _usernameError = 'User ID is required');
      hasErrors = true;
    }
    if (password.isEmpty) {
      setState(() => _passwordError = 'Password is required');
      hasErrors = true;
    }
    if (hasErrors) return;

    if (username != 'admin' || password != 'admin123') {
      setState(() {
        _generalError = 'Invalid credentials. Use id: admin, password: admin123';
      });
      return;
    }

    // ── Credentials accepted — proceed to enrollment ────────────────────
    // The DPoP handshake with the EMM backend is a background telemetry
    // concern and must NOT block the login/enrollment UX. Fire it in the
    // background after a short delay so it doesn't gate the user.
    setState(() => _isLoading = true);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (!mounted) return;

    // Kick off the server handshake in the background (non-blocking).
    _kickoffHandshakeInBackground();

    setState(() => _isLoading = false);
    widget.onSignIn();
  }

  /// Fires the DPoP handshake to the EMM server in the background.
  /// Failures are logged but never surface to the user here — they
  /// will be retried automatically by the telemetry sync loop.
  void _kickoffHandshakeInBackground() {
    Future<void>(() async {
      try {
        final config = await ref.read(mdmConfigProvider.future);
        final payloadService = PayloadService(config);
        final ok = await payloadService.performHandoff();
        debugPrint(
          ok
              ? '[WelcomeScreen] Background handshake succeeded.'
              : '[WelcomeScreen] Background handshake pending — server may be offline.',
        );
      } catch (e) {
        debugPrint('[WelcomeScreen] Background handshake error (non-fatal): $e');
      }
    });
  }


  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    
    return AppScaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: AppSpacing.xl),
              const Center(child: _BrandMark()),
              const SizedBox(height: AppSpacing.xl),
              Text(
                'Welcome to CDOT UMDM',
                style: theme.textTheme.displayMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Your secure companion app for corporate geotracking, device intelligence, and compliance.',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xl),
              
              // Login Card containing input fields
              AppCard(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Secure Administrator Sign In',
                        style: theme.textTheme.titleMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      
                      AppTextField(
                        label: 'Admin ID / User ID',
                        controller: _usernameController,
                        hintText: 'e.g. admin',
                        prefixIcon: Icons.person_outline,
                        errorText: _usernameError,
                        enabled: !_isLoading,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      
                      AppTextField(
                        label: 'Password',
                        controller: _passwordController,
                        hintText: '••••••••',
                        prefixIcon: Icons.lock_outline,
                        obscureText: true,
                        errorText: _passwordError,
                        enabled: !_isLoading,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      
                      if (_generalError != null) ...[
                        Row(
                          children: [
                            const Icon(Icons.error_outline, color: AppColors.danger, size: 16),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: Text(
                                _generalError!,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: AppColors.danger,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      
                      if (_isLoading)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                            child: CircularProgressIndicator(),
                          ),
                        )
                      else
                        AppButton(
                          label: 'Login & Enroll Device',
                          onPressed: _handleLogin,
                          size: AppButtonSize.large,
                          expand: true,
                        ),
                    ],
                  ),
                ),
              ),
              
              if (widget.onPrivacyPolicy != null) ...[
                const SizedBox(height: AppSpacing.xl),
                Center(
                  child: TextButton(
                    onPressed: _isLoading ? null : widget.onPrivacyPolicy,
                    child: Text(
                      'Privacy policy',
                      style: theme.textTheme.labelMedium,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'CDOT logo',
      child: Container(
        width: 80,
        height: 80,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: AppColors.brandPrimary,
          borderRadius: AppRadii.modalAll,
        ),
        child: Text(
          'C',
          style: Theme.of(context).textTheme.displayLarge?.copyWith(
                color: AppColors.brandOnPrimary,
                fontSize: 40,
                fontWeight: FontWeight.w700,
              ),
        ),
      ),
    );
  }
}
