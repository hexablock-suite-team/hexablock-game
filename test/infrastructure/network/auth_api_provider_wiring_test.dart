import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/network/http_auth_api_client.dart';
import 'package:hexa/infrastructure/network/unconfigured_auth_api_client.dart';

void main() {
  group('authApiClientProvider API_BASE_URL wiring', () {
    test(
      'should_wire_unconfigured_auth_api_client_when_api_base_url_is_empty',
      () async {
        // Given
        final container = ProviderContainer(
          overrides: [apiBaseUrlProvider.overrideWithValue('')],
        );
        addTearDown(container.dispose);

        // When
        final client = container.read(authApiClientProvider);

        // Then
        expect(client, isA<UnconfiguredAuthApiClient>());
        await expectLater(
          () => client.login(identifier: 'AliceHex', password: 'password123'),
          throwsA(isA<NetworkUnavailableException>()),
        );
      },
    );

    test(
      'should_wire_http_auth_api_client_when_api_base_url_is_configured',
      () {
        // Given
        final container = ProviderContainer(
          overrides: [
            apiBaseUrlProvider.overrideWithValue('https://api.hexasuite.test'),
          ],
        );
        addTearDown(container.dispose);

        // When
        final client = container.read(authApiClientProvider);

        // Then
        expect(client, isA<HttpAuthApiClient>());
      },
    );
  });
}
