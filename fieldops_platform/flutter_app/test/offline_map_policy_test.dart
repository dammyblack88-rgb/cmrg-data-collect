import 'package:cmrg_data_collect/map/offline_map_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('offline map download accepts exactly 50 MB', () {
    expect(offlineMapDownloadExceedsSizeLimit(offlineMapMaximumBytes), isFalse);
    expect(
      offlineMapDownloadExceedsSizeLimit(offlineMapMaximumBytes + 1),
      isTrue,
    );
  });

  test('custom map downloads require an explicit licensing attestation', () {
    expect(
      offlineMapProviderAllowsDownloads(
        usingDefaultProvider: true,
        customProviderLicensed: false,
      ),
      isTrue,
    );
    expect(
      offlineMapProviderAllowsDownloads(
        usingDefaultProvider: false,
        customProviderLicensed: false,
      ),
      isFalse,
    );
    expect(
      offlineMapProviderAllowsDownloads(
        usingDefaultProvider: false,
        customProviderLicensed: true,
      ),
      isTrue,
    );
  });

  test('formats map storage sizes for progress display', () {
    expect(formatMapBytes(1250000), '1.3 MB');
    expect(formatMapBytes(25000), '25 KB');
  });

  test('saved regions record only a fingerprint of their map style', () {
    final styleUrl = 'https://maps.example/styles/private?token=secret';
    final metadata = offlineMapDownloadMetadata(
      name: 'Lagos survey area',
      styleUrl: styleUrl,
      startedAt: DateTime.utc(2026, 11, 19, 7, 30),
    );

    expect(metadata['name'], 'Lagos survey area');
    expect(metadata['style_fingerprint'], hasLength(64));
    expect(metadata.values, isNot(contains(styleUrl)));
    expect(metadata.values, isNot(contains('secret')));
  });

  test(
    'saved region metadata associates map areas with project and enumerator',
    () {
      final metadata = offlineMapDownloadMetadata(
        name: 'Lagos survey area',
        styleUrl: 'https://maps.example/styles/liberty',
        startedAt: DateTime.utc(2026, 11, 19, 7, 30),
        projectIds: const [12, 12, 18],
        assignmentIds: const [31, 31, 32],
        enumeratorId: 44,
      );

      expect(metadata['project_ids'], const [12, 18]);
      expect(metadata['assignment_ids'], const [31, 32]);
      expect(metadata['enumerator_id'], 44);
    },
  );

  test('saved regions report unknown, changed, and unverified freshness', () {
    final styleUrl = 'https://maps.example/styles/liberty';
    final fingerprint = offlineMapStyleFingerprint(styleUrl);
    final metadata = offlineMapDownloadMetadata(
      name: 'Lagos survey area',
      styleUrl: styleUrl,
      startedAt: DateTime.utc(2026, 11, 19, 7, 30),
    );

    expect(
      offlineMapFreshnessLabel(
        metadata: const {},
        currentStyleFingerprint: fingerprint,
      ),
      'Freshness unknown; refresh before field use.',
    );
    expect(
      offlineMapFreshnessLabel(
        metadata: const {
          'style_fingerprint': '',
          'download_started_at_utc': '2026-11-19T07:30:00Z',
        },
        currentStyleFingerprint: fingerprint,
      ),
      'Freshness unknown; refresh before field use.',
    );
    expect(
      offlineMapFreshnessLabel(
        metadata: metadata,
        currentStyleFingerprint: offlineMapStyleFingerprint(
          'https://maps.example/styles/updated',
        ),
      ),
      'Map style changed; refresh before field use.',
    );
    expect(
      offlineMapFreshnessLabel(
        metadata: metadata,
        currentStyleFingerprint: fingerprint,
      ),
      'Started 2026-11-19; map data freshness is unverified.',
    );
  });
}
