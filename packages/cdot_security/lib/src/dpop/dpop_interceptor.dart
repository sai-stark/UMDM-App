import 'package:dio/dio.dart';

import 'dpop_nonce_cache.dart';
import 'dpop_proof_builder.dart';

/// Returns the current DPoP-bound access token, or null if the request should
/// be sent without an `Authorization` header (e.g. the initial handoff call
/// or the `/token` request itself).
typedef AccessTokenProvider = Future<String?> Function();

/// Dio interceptor implementing RFC 9449 (DPoP) for outgoing HTTP traffic.
///
/// On every request, attaches a freshly-minted DPoP proof header. When an
/// access token is supplied by [accessTokenProvider], switches the
/// `Authorization` scheme from `Bearer` to `DPoP`, includes the `ath` claim
/// in the proof, and adds the server-issued nonce when one has been seen
/// for the request's origin.
///
/// On responses (success or error), captures any `DPoP-Nonce` header into
/// [nonceCache].
///
/// On `401` with `WWW-Authenticate: DPoP error="use_dpop_nonce"` — or `400`
/// with a `{"error":"use_dpop_nonce"}` body for the token endpoint — retries
/// the request once with the freshly captured nonce.
class DpopInterceptor extends Interceptor {
  DpopInterceptor({
    required this.dio,
    required this.proofBuilder,
    required this.nonceCache,
    required this.accessTokenProvider,
  });

  static const String _retriedKey = 'cdot_security.dpop.retried';

  final Dio dio;
  final DpopProofBuilder proofBuilder;
  final DpopNonceCache nonceCache;
  final AccessTokenProvider accessTokenProvider;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    try {
      final token = await accessTokenProvider();
      final nonce = nonceCache.read(options.uri);

      final proof = await proofBuilder.build(
        httpMethod: options.method,
        uri: options.uri,
        accessToken: token,
        nonce: nonce,
      );

      options.headers['DPoP'] = proof;
      if (token != null) {
        options.headers['Authorization'] = 'DPoP $token';
      }
      handler.next(options);
    } catch (e, st) {
      handler.reject(
        DioException(
          requestOptions: options,
          error: e,
          stackTrace: st,
        ),
      );
    }
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    _captureNonce(response);
    handler.next(response);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final response = err.response;
    if (response == null) {
      handler.next(err);
      return;
    }

    _captureNonce(response);

    final alreadyRetried = err.requestOptions.extra[_retriedKey] == true;
    if (alreadyRetried || !_isUseDpopNonce(response)) {
      handler.next(err);
      return;
    }
    if (nonceCache.read(err.requestOptions.uri) == null) {
      // Server signalled use_dpop_nonce but failed to provide one — give up
      // rather than loop on stale state.
      handler.next(err);
      return;
    }

    try {
      final retry = err.requestOptions
        ..extra[_retriedKey] = true
        ..headers.remove('DPoP')
        ..headers.remove('Authorization');
      final retried = await dio.fetch<dynamic>(retry);
      handler.resolve(retried);
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  void _captureNonce(Response<dynamic> response) {
    final nonce = response.headers.value('DPoP-Nonce');
    if (nonce != null && nonce.isNotEmpty) {
      nonceCache.write(response.requestOptions.uri, nonce);
    }
  }

  bool _isUseDpopNonce(Response<dynamic> response) {
    final code = response.statusCode;
    if (code == 401) {
      final header = response.headers.value('www-authenticate');
      return header != null && header.toLowerCase().contains('use_dpop_nonce');
    }
    if (code == 400) {
      final body = response.data;
      if (body is Map && body['error'] == 'use_dpop_nonce') return true;
    }
    return false;
  }
}
