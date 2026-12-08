import 'dart:async';
import 'dart:convert';

import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:http/http.dart' as http;

/// REST + JWT HTTP implementation of [IProgressSyncApiClient] using
/// `package:http` (`UC-016`, `RF-011`, `RNF-07`, `ADR-0012`).
///
/// Pure Dart (zero `package:flutter` imports) so contract tests in
/// `test/contracts/` execute directly under `dart test`.
final class HttpProgressSyncApiClient implements IProgressSyncApiClient {
  final Uri _baseUrl;
  final http.Client _client;
  final bool _ownsClient;
  final Duration _timeout;
  final ProgressSyncMapper _mapper;

  HttpProgressSyncApiClient({
    required Uri baseUrl,
    http.Client? client,
    Duration timeout = const Duration(seconds: 15),
    ProgressSyncMapper mapper = const ProgressSyncMapper(),
  }) : _baseUrl = _stripTrailingSlash(baseUrl),
       _client = client ?? http.Client(),
       _ownsClient = client == null,
       _timeout = timeout,
       _mapper = mapper;

  @override
  Future<Map<String, Progress>> fetchProgress({
    required String accessToken,
  }) async {
    final uri = _resolveEndpoint('/progress');
    final http.Response response;
    try {
      response = await _client
          .get(
            uri,
            headers: <String, String>{
              'Authorization': 'Bearer $accessToken',
              'Accept': 'application/json',
            },
          )
          .timeout(_timeout);
    } on AuthSyncException {
      rethrow;
    } on Object {
      throw const NetworkUnavailableException();
    }

    if (response.statusCode == 200) {
      try {
        return _mapper.decodeFetchResponse(response.body);
      } on FormatException {
        throw const NetworkUnavailableException(
          'Malformed progress response from server',
        );
      }
    }

    throw ProgressSyncErrorMapper.mapError(
      statusCode: response.statusCode,
      body: response.body,
    );
  }

  @override
  Future<Progress> upsertProgress({
    required String accessToken,
    required Progress progress,
  }) async {
    final uri = _resolveEndpoint('/progress');
    final payload = _mapper.encodeUpsertRequest(progress);
    final http.Response response;
    try {
      response = await _client
          .put(
            uri,
            headers: <String, String>{
              'Authorization': 'Bearer $accessToken',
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
        return _mapper.decodeUpsertResponse(response.body);
      } on FormatException {
        throw const NetworkUnavailableException(
          'Malformed progress upsert response from server',
        );
      }
    }

    throw ProgressSyncErrorMapper.mapError(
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
