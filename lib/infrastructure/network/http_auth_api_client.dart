import 'dart:async';
import 'dart:convert';

import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:http/http.dart' as http;

/// REST + JWT HTTP implementation of [IAuthApiClient] using `package:http`
/// (`UC-012`, `UC-013`, `RF-002`, `RF-003`, `ADR-0012`).
///
/// Pure Dart (zero `package:flutter` imports) so contract tests in
/// `test/contracts/` execute directly under `dart test`.
final class HttpAuthApiClient implements IAuthApiClient {
  final Uri _baseUrl;
  final http.Client _client;
  final bool _ownsClient;
  final Duration _timeout;

  HttpAuthApiClient({
    required Uri baseUrl,
    http.Client? client,
    this._timeout = const Duration(seconds: 15),
  }) : _baseUrl = _stripTrailingSlash(baseUrl),
       _client = client ?? http.Client(),
       _ownsClient = client == null;

  @override
  Future<AuthSession> login({
    required String identifier,
    required String password,
  }) async {
    final requestDto = LoginRequestDto(
      identifier: identifier,
      password: password,
    );
    return _postAuth(endpointPath: '/auth/login', payload: requestDto.toJson());
  }

  @override
  Future<AuthSession> register({
    required String username,
    required String email,
    required String password,
  }) async {
    final requestDto = RegisterRequestDto(
      username: username,
      email: email,
      password: password,
    );
    return _postAuth(
      endpointPath: '/auth/register',
      payload: requestDto.toJson(),
    );
  }

  Future<AuthSession> _postAuth({
    required String endpointPath,
    required Map<String, Object?> payload,
  }) async {
    final uri = _resolveEndpoint(endpointPath);

    final http.Response response;
    try {
      response = await _client
          .post(
            uri,
            headers: const <String, String>{
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(payload),
          )
          .timeout(_timeout);
    } on AuthSyncException {
      rethrow;
    } on Object {
      throw const NetworkUnavailableException();
    }

    if (response.statusCode == 200 || response.statusCode == 201) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is! Map<Object?, Object?>) {
          throw const FormatException('Expected JSON object');
        }
        final map = <String, Object?>{
          for (final entry in decoded.entries)
            if (entry.key is String) entry.key as String: entry.value,
        };
        return AuthResponseDto.fromJson(map).toApplication();
      } on FormatException {
        throw const NetworkUnavailableException(
          'Malformed authentication response from server',
        );
      }
    }

    throw AuthApiErrorMapper.mapAuthError(
      statusCode: response.statusCode,
      body: response.body,
    );
  }

  /// Releases the underlying HTTP client when owned by this instance.
  void close() {
    if (_ownsClient) {
      _client.close();
    }
  }

  Uri _resolveEndpoint(String endpointPath) {
    final cleanEndpoint = endpointPath.startsWith('/')
        ? endpointPath
        : '/$endpointPath';
    final basePath = _baseUrl.path;
    return _baseUrl.replace(path: '$basePath$cleanEndpoint');
  }

  static Uri _stripTrailingSlash(Uri uri) {
    if (!uri.path.endsWith('/')) {
      return uri;
    }
    return uri.replace(path: uri.path.substring(0, uri.path.length - 1));
  }
}
