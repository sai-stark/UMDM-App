import 'dart:async';

import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_security/cdot_security.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../device/services/device_service.dart';

/// Debug-only screen that exercises the cdot_security platform plugin so the
/// dev can verify each step of the Phase 3 + 4 lifecycle in logcat.
///
/// Every action prints a `[SEC] …` line via `debugPrint`, which Talker
/// captures (the launcher patches `debugPrint` to route through it).
class SecurityDebugScreen extends ConsumerStatefulWidget {
  const SecurityDebugScreen({super.key});

  @override
  ConsumerState<SecurityDebugScreen> createState() =>
      _SecurityDebugScreenState();
}

class _SecurityDebugScreenState extends ConsumerState<SecurityDebugScreen> {
  static const String _alias = 'cdot.dpop.agent.key';

  final _keystore = KeystoreService();
  final _agentFactory = AgentUuidFactory();
  final _nonceBuilder = NonceBuilder();
  final _appStateReporter = AppStateReporter();

  bool _busy = false;
  bool? _strongBoxAvailable;
  bool? _keyExists;
  EcPublicJwk? _jwk;
  String? _thumbprint;
  AgentUuid? _agent;
  IntegrityNonce? _nonce;
  DateTime? _agentPublishedAt;
  String? _lastError;

  Timer? _ttlTicker;
  Duration _ttlRemaining = Duration.zero;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _ttlTicker?.cancel();
    super.dispose();
  }

  Future<void> _withBusy(Future<void> Function() body) async {
    setState(() {
      _busy = true;
      _lastError = null;
    });
    try {
      await body();
    } catch (e, st) {
      debugPrint('[SEC] ERROR: $e\n$st');
      setState(() => _lastError = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refresh() async {
    await _withBusy(() async {
      final sb = await _keystore.strongBoxAvailable();
      final exists = await _keystore.keyExists(_alias);
      EcPublicJwk? jwk;
      String? thumb;
      if (exists) {
        jwk = await _keystore.getPublicJwk(_alias);
        thumb = jwk.thumbprint;
      }
      debugPrint('[SEC] StrongBox available: $sb');
      debugPrint('[SEC] Key exists: $exists');
      if (jwk != null) {
        debugPrint('[SEC] Public JWK: ${jwk.toJson()}');
        debugPrint('[SEC] JWK thumbprint (RFC 7638): $thumb');
      }
      if (!mounted) return;
      setState(() {
        _strongBoxAvailable = sb;
        _keyExists = exists;
        _jwk = jwk;
        _thumbprint = thumb;
      });
    });
  }

  Future<void> _generate({required bool requireStrongBox}) async {
    await _withBusy(() async {
      // KeystoreDpopService rejects regeneration; drop any existing key first.
      if (await _keystore.keyExists(_alias)) {
        await _keystore.deleteKey(_alias);
        debugPrint('[SEC] Existing key deleted before regenerate');
      }
      debugPrint(
        '[SEC] Generating key (alias=$_alias, requireStrongBox=$requireStrongBox)…',
      );
      final strongBoxBacked = await _keystore.generateKeypair(
        alias: _alias,
        requireStrongBox: requireStrongBox,
      );
      final jwk = await _keystore.getPublicJwk(_alias);
      final thumb = jwk.thumbprint;
      debugPrint(
        '[SEC] Generated key — alias=$_alias strongBoxBacked=$strongBoxBacked',
      );
      debugPrint('[SEC] Public JWK: ${jwk.toJson()}');
      debugPrint('[SEC] JWK thumbprint (RFC 7638): $thumb');
      if (!mounted) return;
      setState(() {
        _keyExists = true;
        _jwk = jwk;
        _thumbprint = thumb;
      });
    });
  }

  Future<void> _delete() async {
    await _withBusy(() async {
      await _keystore.deleteKey(_alias);
      debugPrint('[SEC] Key deleted');
      if (!mounted) return;
      setState(() {
        _keyExists = false;
        _jwk = null;
        _thumbprint = null;
      });
    });
  }

  Future<void> _issueAgent() async {
    final deviceId = await DeviceService().androidId();
    final agent = _agentFactory.issue(deviceId: deviceId);
    debugPrint(
      '[SEC] agent_uuid issued: ${agent.id} (ttl=${agent.ttl.inSeconds}s)',
    );
    if (!mounted) return;
    setState(() {
      _agent = agent;
      _nonce = null; // any prior nonce is no longer valid for this agent
      _agentPublishedAt = null; // and the previous publish no longer applies
      _ttlRemaining = agent.ttl;
    });
    _ttlTicker?.cancel();
    _ttlTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      final a = _agent;
      if (a == null) return;
      final remaining = a.remaining(DateTime.now());
      if (remaining == Duration.zero) {
        debugPrint('[SEC] agent_uuid expired: ${a.id}');
        _ttlTicker?.cancel();
      }
      if (mounted) setState(() => _ttlRemaining = remaining);
    });
  }

  void _clearAgent() {
    debugPrint('[SEC] agent_uuid cleared (manual)');
    _ttlTicker?.cancel();
    setState(() {
      _agent = null;
      _nonce = null;
      _agentPublishedAt = null;
      _ttlRemaining = Duration.zero;
    });
  }

  Future<void> _publishAgentUuid() async {
    final a = _agent;
    if (a == null) return;
    await _withBusy(() async {
      debugPrint('[SEC] Publishing keyed app state: ${a.id} → DPC');
      final ok = await _appStateReporter.publishAgentUuid(a.id);
      debugPrint(
        '[SEC] Publish keyed app state result: ${ok ? "shipped" : "dropped"}',
      );
      if (!mounted) return;
      setState(() {
        _agentPublishedAt = ok ? DateTime.now() : null;
      });
    });
  }

  void _computeNonce() {
    final a = _agent;
    if (a == null) return;
    final n = _nonceBuilder.build(a);
    debugPrint(
      '[SEC] nonce computed: ${n.value} (input="${n.derivationInput}", sha256, b64url)',
    );
    setState(() => _nonce = n);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppScaffold(
      appBar: const AppAppBar(title: 'Security debug'),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        children: [
          // ---- Hardware Keystore ---------------------------------------
          const AppSectionHeader(label: 'Hardware Keystore'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _kv('StrongBox available', _strongBoxAvailable?.toString()),
                  _kv('Key exists', _keyExists?.toString()),
                  _kv('Thumbprint', _thumbprint),
                  if (_jwk != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text('Public JWK', style: theme.textTheme.labelLarge),
                    const SizedBox(height: AppSpacing.xxs),
                    _CopyableMono(text: _formatJwk(_jwk!)),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                AppButton(
                  label: 'Generate (StrongBox)',
                  onPressed: _busy
                      ? null
                      : () => _generate(requireStrongBox: true),
                ),
                AppButton(
                  label: 'Generate (TEE)',
                  variant: AppButtonVariant.secondary,
                  onPressed: _busy
                      ? null
                      : () => _generate(requireStrongBox: false),
                ),
                AppButton(
                  label: 'Refresh',
                  variant: AppButtonVariant.tertiary,
                  onPressed: _busy ? null : _refresh,
                ),
                AppButton(
                  label: 'Delete key',
                  variant: AppButtonVariant.tertiary,
                  onPressed:
                      (_busy || _keyExists != true) ? null : _delete,
                ),
              ],
            ),
          ),

          // ---- Agent UUID ---------------------------------------------
          const SizedBox(height: AppSpacing.md),
          const AppSectionHeader(label: 'Agent UUID (Phase 3)'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _kv('id', _agent?.id),
                  _kv(
                    'issued at',
                    _agent?.issuedAt.toUtc().toIso8601String(),
                  ),
                  _kv(
                    'ttl',
                    _agent == null ? null : '${_agent!.ttl.inSeconds}s',
                  ),
                  _kv(
                    'remaining',
                    _agent == null
                        ? null
                        : '${_ttlRemaining.inSeconds}s'
                            '${_ttlRemaining == Duration.zero ? "  (expired)" : ""}',
                  ),
                  _kv(
                    'published to DPC',
                    _agentPublishedAt?.toUtc().toIso8601String(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                AppButton(
                  label: 'Issue agent_uuid',
                  onPressed: _busy ? null : _issueAgent,
                ),
                AppButton(
                  label: 'Publish to DPC',
                  variant: AppButtonVariant.secondary,
                  onPressed: (_busy ||
                          _agent == null ||
                          _agent!.isExpired(DateTime.now()))
                      ? null
                      : _publishAgentUuid,
                ),
                AppButton(
                  label: 'Clear',
                  variant: AppButtonVariant.tertiary,
                  onPressed:
                      (_busy || _agent == null) ? null : _clearAgent,
                ),
              ],
            ),
          ),

          // ---- Nonce ---------------------------------------------------
          const SizedBox(height: AppSpacing.md),
          const AppSectionHeader(label: 'Integrity nonce (Phase 4)'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _kv('value (43-char b64url)', _nonce?.value),
                  if (_nonce != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'derivation input',
                      style: theme.textTheme.labelLarge,
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    _CopyableMono(text: _nonce!.derivationInput),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: AppButton(
              label: 'Compute nonce',
              onPressed: (_busy ||
                      _agent == null ||
                      _agent!.isExpired(DateTime.now()))
                  ? null
                  : _computeNonce,
            ),
          ),

          if (_lastError != null)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Text(
                _lastError!,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.error),
              ),
            ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: AppSpacing.md),
              child: Center(child: CircularProgressIndicator()),
            ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }

  Widget _kv(String key, String? value) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 160,
            child: Text(key, style: theme.textTheme.labelLarge),
          ),
          Expanded(
            child: SelectableText(
              value ?? '—',
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }

  static String _formatJwk(EcPublicJwk j) {
    final m = j.toJson();
    final keys = m.keys.toList()..sort();
    return keys.map((k) => '"$k": "${m[k]}"').join(',\n');
  }
}

class _CopyableMono extends StatelessWidget {
  const _CopyableMono({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPress: () async {
        await Clipboard.setData(ClipboardData(text: text));
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Copied'),
            duration: Duration(seconds: 1),
          ),
        );
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.xs),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: AppRadii.smallAll,
        ),
        child: SelectableText(
          text,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
        ),
      ),
    );
  }
}

/// Compile-time guard so callers don't accidentally route to this screen
/// in release builds.
const bool kSecurityDebugAvailable = kDebugMode;
