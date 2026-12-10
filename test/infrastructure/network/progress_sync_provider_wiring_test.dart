import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/network/http_progress_sync_api_client.dart';
import 'package:hexa/infrastructure/network/unconfigured_progress_sync_api_client.dart';

void main() {
  group('progressSyncApiClientProvider API_BASE_URL wiring', () {
    test(
      'should_wire_unconfigured_progress_sync_api_client_when_api_base_url_is_empty',
      () async {
        // Given
        final container = ProviderContainer(
          overrides: [apiBaseUrlProvider.overrideWithValue('')],
        );
        addTearDown(container.dispose);

        // When
        final client = container.read(progressSyncApiClientProvider);

        // Then
        expect(client, isA<UnconfiguredProgressSyncApiClient>());
        await expectLater(
          () => client.fetchProgress(accessToken: 'jwt'),
          throwsA(isA<NetworkUnavailableException>()),
        );
      },
    );

    test(
      'should_wire_http_progress_sync_api_client_when_api_base_url_is_configured',
      () {
        // Given
        final container = ProviderContainer(
          overrides: [
            apiBaseUrlProvider.overrideWithValue('https://api.hexasuite.test'),
          ],
        );
        addTearDown(container.dispose);

        // When
        final client = container.read(progressSyncApiClientProvider);

        // Then
        expect(client, isA<HttpProgressSyncApiClient>());
      },
    );
  });
}
