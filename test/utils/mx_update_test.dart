import 'package:PiliPlus/http/api.dart';
import 'package:PiliPlus/utils/update.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _release(
  String tag,
  List<Map<String, String>> assets, {
  bool draft = false,
  bool prerelease = false,
}) => {
  'tag_name': tag,
  'draft': draft,
  'prerelease': prerelease,
  'assets': assets,
};

Map<String, String> _asset(
  String name, {
  String repo = 'MXWF0/PiliPlus_MX',
}) => {
  'name': name,
  'browser_download_url':
      'https://github.com/$repo/releases/download/v-test/$name',
};

void main() {
  test(
    'offline release lookup preserves the transport error before parsing',
    () async {
      final dio = Dio();
      addTearDown(() => dio.close(force: true));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.reject(
              DioException.connectionError(
                requestOptions: options,
                reason: 'offline',
              ),
            );
          },
        ),
      );
      await expectLater(
        Update.fetchMxRelease(dio),
        throwsA(
          isA<DioException>().having(
            (e) => e.type,
            'type',
            DioExceptionType.connectionError,
          ),
        ),
      );
    },
  );

  test(
    'rate limited API uses the official latest tag and its APK only',
    () async {
      final dio = Dio();
      addTearDown(() => dio.close(force: true));
      const releases = 'https://github.com/MXWF0/PiliPlus_MX/releases';
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) {
            expect(request.followRedirects, isFalse);
            switch (request.path) {
              case Api.mxReleases:
                handler.reject(
                  DioException.badResponse(
                    statusCode: 403,
                    requestOptions: request,
                    response: Response(
                      requestOptions: request,
                      statusCode: 403,
                    ),
                  ),
                );
              case '$releases/latest':
                handler.resolve(
                  Response(
                    requestOptions: request,
                    statusCode: 302,
                    headers: Headers.fromMap({
                      'location': ['$releases/tag/v2.3.3'],
                    }),
                  ),
                );
              case '$releases/expanded_assets/v2.3.3':
                handler.resolve(
                  Response(
                    requestOptions: request,
                    statusCode: 200,
                    data: '''
              <a href="/MXWF0/PiliPlus_MX/releases/download/v2.3.3/PiliPlus_MX_2.3.3.apk">apk</a>
              <a href="/other/repo/releases/download/v2.3.3/PiliPlus_MX_bad.apk">other</a>
            ''',
                  ),
                );
              default:
                fail(request.path);
            }
          },
        ),
      );
      final update = await Update.fetchMxRelease(
        dio,
        currentVersion: '2.3.2-MX',
      );
      expect(update?['assets'], [
        {
          'name': 'PiliPlus_MX_2.3.3.apk',
          'browser_download_url':
              '$releases/download/v2.3.3/PiliPlus_MX_2.3.3.apk',
        },
      ]);
      expect(
        await Update.fetchMxRelease(dio, currentVersion: '2.3.4-MX'),
        isNull,
      );
    },
  );

  test('automatic update source is the MX fork', () {
    expect(
      Api.mxReleases,
      'https://api.github.com/repos/MXWF0/PiliPlus_MX/releases',
    );
  });

  test('skips original packages, cross-repository URLs and previews', () {
    final original = _asset('PiliPlus_4.0.0.apk');
    final wrongRepo = _asset(
      'PiliPlus_MX_4.0.0.apk',
      repo: 'bggRGjQaUbCoE/PiliPlus',
    );
    final wanted = _asset('PiliPlus_MX_2.3.0.apk');
    final data = Update.latestMxRelease([
      _release('v4.0.0', [original, wrongRepo]),
      _release('v3.0.0', [_asset('PiliPlus_MX_3.0.0.apk')], prerelease: true),
      _release('v2.4.0', [_asset('PiliPlus_MX_2.4.0.apk')], draft: true),
      _release('v2.2.9', [_asset('PiliPlus_MX_2.2.9.apk')]),
      _release('v2.3.0', [wanted, original, wrongRepo]),
    ], currentVersion: '2.2.0');
    expect(data?['tag_name'], 'v2.3.0');
    expect(data?['assets'], [wanted]);
  });

  test('keeps current MX version when only equal or older packages exist', () {
    expect(
      Update.latestMxRelease([
        _release('v2.2.0', [_asset('PiliPlus_MX_2.2.0.apk')]),
        _release('v2.1.7', [_asset('PiliPlus_MX_2.1.7.apk')]),
      ], currentVersion: '2.2.0'),
      isNull,
    );
  });

  test('compares MX version suffixes by their numeric versions', () {
    final asset = _asset('PiliPlus_MX_2.3.0.apk');
    expect(
      Update.latestMxRelease([
        _release('v2.3.0-MX', [asset]),
      ], currentVersion: '2.3.0-MX'),
      isNull,
    );
    expect(
      Update.latestMxRelease([
        _release('v2.3.0-MX', [asset]),
      ], currentVersion: '2.2.1'),
      isNotNull,
    );
  });

  test('unknown local build and newer local versions suppress updates', () {
    final asset = _asset('PiliPlus_MX_2.3.1-MX.apk');
    final releases = [
      _release('V2.3.1-mX+5620', [asset]),
    ];
    for (final installed in ['SNAPSHOT', '2.4.0-beta.2', 'V2.3.2-mx+5621']) {
      expect(
        Update.latestMxRelease(releases, currentVersion: installed),
        isNull,
      );
    }
    expect(
      Update.latestMxRelease(releases, currentVersion: 'V2.3.0-Mx+5619'),
      isNotNull,
    );
  });

  test('rejects traversing and escaped-separator download paths', () {
    final asset = _asset('PiliPlus_MX_2.3.1.apk');
    final invalid = [
      for (final tail in [
        '../outside.apk',
        '%2e%2e/outside.apk',
        'v-test/%2F..%2Foutside.apk',
        'v-test/%5C..%5Coutside.apk',
      ])
        {
          ...asset,
          'browser_download_url':
              'https://github.com/MXWF0/PiliPlus_MX/releases/download/$tail',
        },
    ];
    final release = Update.latestMxRelease(
      [
        _release('v2.3.1', [asset, ...invalid]),
      ],
      currentVersion: '2.3.0',
    );
    expect(release?['assets'], [asset]);
  });

  test('checks all Android ABIs and matches desktop assets without case sensitivity', () {
    final fallback = _asset('PiliPlus_MX_2.3.1-MX_5620_ARMEABI-V7A.APK');
    final universal = _asset('PiliPlus_MX_2.3.1-MX.apk');
    final desktop = _asset('PiliPlus_MX_Windows_X64.ZIP');
    expect(
      Update.matchingAsset(
        [universal, fallback],
        platform: 'android',
        supportedAbis: ['arm64-v8a', 'armeabi-v7a'],
      ),
      fallback,
    );
    expect(
      Update.matchingAsset(
        [universal],
        platform: 'android',
        supportedAbis: ['arm64-v8a'],
      ),
      universal,
    );
    expect(
      Update.matchingAsset([desktop], platform: 'windows', ext: 'zip'),
      desktop,
    );
    expect(
      Update.matchingAsset(
        [_asset('PiliPlus_MX_2.3.1_x86_64.apk')],
        platform: 'android',
        supportedAbis: ['x86'],
      ),
      isNull,
    );
  });
}
