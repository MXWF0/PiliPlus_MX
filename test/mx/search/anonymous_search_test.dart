import 'dart:typed_data';

import 'package:PiliPlus/http/api.dart';
import 'package:PiliPlus/http/init.dart';
import 'package:PiliPlus/http/search.dart';
import 'package:PiliPlus/models/common/account_type.dart';
import 'package:PiliPlus/models/search/result.dart';
import 'package:PiliPlus/mx/storage/settings_snapshot.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/accounts/account.dart';
import 'package:PiliPlus/utils/accounts/account_manager/account_mgr.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';

void main() {
  test(
    'guest search isolates cookies, account headers and app access keys',
    () async {
      GStorage.setting = await Hive.openBox('setting', bytes: Uint8List(0));
      GStorage.localCache = await Hive.openBox(
        'localCache',
        bytes: Uint8List(0),
      );
      addTearDown(Hive.close);
      final requests = <RequestOptions>[];
      const key = '0123456789abcdef0123456789abcdef';
      Request();
      Request.dio.interceptors
        ..add(AccountManager())
        ..add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              final data = switch (options.path) {
                '/x/frontend/finger/spi' => {
                  'code': 0,
                  'data': {'b_3': 'guest-id', 'b_4': 'guest-id-4'},
                },
                Api.userInfo when options.extra['account'] is NoAccount => {
                  'code': -101,
                  'data': {
                    'wbi_img': {
                      'img_url': 'https://i.example/$key.png',
                      'sub_url': 'https://i.example/$key.png',
                    },
                  },
                },
                _ => {'code': -101, 'message': 'test response'},
              };
              requests.add(options);
              handler.resolve(Response(requestOptions: options, data: data));
            },
          ),
        );
      final login = LoginAccount(
        BiliCookieJar.fromJson({'SESSDATA': 'signed-in', 'DedeUserID': '123'}),
        'test-app-token',
        null,
      );
      Accounts.accountMode[AccountType.recommend.index] = login;
      Accounts.accountMode[AccountType.main.index] = login;

      Future<List<RequestOptions>> search({String? gaia}) async {
        final start = requests.length;
        await SearchHttp.searchByType<SearchVideoData>(
          searchType: .all,
          keyword: '猫 & 狗',
          page: 3,
          gaiaVtoken: gaia,
          onSuccess: (_) {},
        );
        await SearchHttp.searchSuggest(term: '猫');
        await SearchHttp.searchDefault();
        await SearchHttp.searchTrending();
        await SearchHttp.searchRecommend();
        return requests
            .skip(start)
            .where(
              (r) => const {
                Api.searchAll,
                Api.searchSuggest,
                Api.searchDefault,
                Api.searchTrending,
                Api.searchRecommend,
              }.contains(r.path),
            )
            .toList();
      }

      expect(Pref.anonymousSearch, isFalse);
      final signedIn = await search(gaia: 'account-challenge');
      expect(signedIn, hasLength(5));
      expect(signedIn.first.headers['cookie'], contains('SESSDATA=signed-in'));
      expect(
        signedIn.first.queryParameters['gaia_vtoken'],
        'account-challenge',
      );
      expect(signedIn.last.queryParameters['access_key'], 'test-app-token');
      expect(
        requests.singleWhere((r) => r.path == Api.userInfo).extra['account'],
        isA<NoAccount>(),
      );

      await GStorage.putSetting(SettingBoxKey.anonymousSearch, true);
      final guest = await search(gaia: 'account-challenge');
      expect(guest, hasLength(5));
      expect(guest.first.queryParameters['page'], 3);
      expect(guest.first.queryParameters['w_rid'], isNotEmpty);
      for (final request in guest) {
        expect(request.extra['account'], same(AnonymousAccount()));
        expect(request.headers['cookie'] ?? '', isNot(contains('SESSDATA')));
        expect(request.headers, isNot(contains('x-bili-mid')));
        expect(request.queryParameters, isNot(contains('access_key')));
        expect(request.queryParameters, isNot(contains('gaia_vtoken')));
      }
      expect(Accounts.main, same(login));
      await Request().get(Api.userInfo);
      expect(requests.last.headers['cookie'], contains('SESSDATA=signed-in'));
      await GStorage.putSetting(SettingBoxKey.anonymousSearch, false);
      expect(
        (await search()).first.headers['cookie'],
        contains('SESSDATA=signed-in'),
      );
    },
  );

  test('settings backup accepts only a boolean search preference', () {
    const key = SettingBoxKey.anonymousSearch;
    expect(readSettingsBox({key: true}, 'setting'), {key: true});
    expect(
      () => readSettingsBox({key: 'true'}, 'setting'),
      throwsFormatException,
    );
  });
}
