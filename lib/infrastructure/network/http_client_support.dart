import 'dart:async';

import 'package:hexa/application/application.dart';
import 'package:http/http.dart' as http;

/// Shared pure-Dart HTTP transport helpers for infrastructure API clients
/// (`ADR-0012`).
///
/// Kept free of `package:flutter` imports so contract tests in
/// `test/contracts/` execute directly under `dart test`.
abstract final class HttpClientSupport {
  static Uri stripTrailingSlash(Uri uri) {
    if (!uri.path.endsWith('/')) {
      return uri;
    }
    return uri.replace(path: uri.path.substring(0, uri.path.length - 1));
  }

  static Uri resolveEndpoint(Uri baseUrl, String endpointPath) {
    final cleanEndpoint = endpointPath.startsWith('/')
        ? endpointPath
        : '/$endpointPath';
    return baseUrl.replace(path: '${baseUrl.path}$cleanEndpoint');
  }

  static Future<http.Response> send(
    Future<http.Response> Function() request, {
    required Duration timeout,
  }) async {
    try {
      return await request().timeout(timeout);
    } on AuthSyncException {
      rethrow;
    } on Object {
      throw const NetworkUnavailableException();
    }
  }
}
