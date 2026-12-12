// Wbi签名 用于生成 REST API 请求中的 w_rid 和 wts 字段
// https://github.com/SocialSisterYi/bilibili-API-collect/blob/master/docs/misc/sign/wbi.md
// import md5 from 'md5'
// import axios from 'axios'
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:PiliPlus/http/api.dart';
import 'package:PiliPlus/http/init.dart';
import 'package:PiliPlus/utils/accounts/account.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:hive_ce/hive.dart';

abstract final class WbiSign {
  static Box get _localCache => GStorage.localCache;
  static final RegExp _chrFilter = RegExp(r"[!\'\(\)\*]");
  static const _mixinKeyEncTab = <int>[
    46,
    47,
    18,
    2,
    53,
    8,
    23,
    32,
    15,
    50,
    10,
    31,
    58,
    3,
    45,
    35,
    27,
    43,
    5,
    49,
    33,
    9,
    42,
    19,
    29,
    28,
    14,
    39,
    12,
    38,
    41,
    13,
  ];
  static final _minKeyLength = _mixinKeyEncTab.reduce(math.max) + 1;

  static Future<String>? _future;
  static DateTime? _requestDate;

  // 对 imgKey 和 subKey 进行字符顺序打乱编码
  static String getMixinKey(String orig) {
    return String.fromCharCodes(_mixinKeyEncTab.map(orig.codeUnitAt));
  }

  // 为请求参数进行 wbi 签名
  static void encWbi(Map<String, Object> params, String mixinKey) {
    params.remove('w_rid');
    params['wts'] = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    // 按照 key 重排参数
    final List<String> keys = params.keys.toList()..sort();
    final queryStr = keys
        .map(
          (i) =>
              '${Uri.encodeComponent(i)}=${Uri.encodeComponent(params[i].toString().replaceAll(_chrFilter, ''))}',
        )
        .join('&');
    params['w_rid'] = md5
        .convert(utf8.encode(queryStr + mixinKey))
        .toString(); // 计算 w_rid
  }

  static Future<String> _getWbiKeys(DateTime date) async {
    final resp = await Request().get(
      Api.userInfo,
      options: Options(extra: {'account': const NoAccount()}),
    );
    if (resp.data case {
      'data': {
        'wbi_img': {'img_url': final String image, 'sub_url': final String sub},
      },
    }) {
      final imageKey = _keyFromUrl(image);
      final subKey = _keyFromUrl(sub);
      if (imageKey.isEmpty || subKey.isEmpty) return '';
      final key = imageKey + subKey;
      if (key.length < _minKeyLength) return '';
      final mixinKey = getMixinKey(key);
      if (_requestDate == date) {
        await _localCache.putAll({
          LocalCacheKey.mixinKey: mixinKey,
          LocalCacheKey.timeStamp: date.millisecondsSinceEpoch,
        });
      }
      return mixinKey;
    } else {
      return '';
    }
  }

  static String _keyFromUrl(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        uri.host.isEmpty ||
        uri.pathSegments.isEmpty) {
      return '';
    }
    final file = uri.pathSegments.last;
    final dot = file.lastIndexOf('.');
    return dot == -1 ? file : file.substring(0, dot);
  }

  static bool isSameDay(DateTime a, DateTime b) {
    const beijingOffset = Duration(hours: 8);
    final first = a.toUtc().add(beijingOffset);
    final second = b.toUtc().add(beijingOffset);
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  static FutureOr<String> getWbiKeys() {
    final nowDate = DateTime.now();
    if (isSameDay(
      DateTime.fromMillisecondsSinceEpoch(
        _localCache.get(LocalCacheKey.timeStamp, defaultValue: 0) as int,
      ),
      nowDate,
    )) {
      final String? mixinKey = _localCache.get(LocalCacheKey.mixinKey);
      if (mixinKey != null && mixinKey.isNotEmpty) return mixinKey;
    }
    if (_future != null && isSameDay(_requestDate!, nowDate)) return _future!;
    _requestDate = nowDate;
    return _future = _getWbiKeys(nowDate).whenComplete(() {
      if (_requestDate == nowDate) _future = null;
    });
  }

  static Future<Map<String, Object>> makSign(
    Map<String, Object> params, {
    CancelToken? cancelToken,
  }) async {
    // params 为需要加密的请求参数
    if (cancelToken?.isCancelled == true) throw cancelToken!.cancelError!;
    final keys = getWbiKeys();
    // The key request is shared by callers, so only cancel this caller's wait.
    final mixinKey = keys is Future<String> && cancelToken != null
        ? await Future.any([
            keys,
            cancelToken.whenCancel.then<String>((error) => throw error),
          ])
        : await keys;
    encWbi(params, mixinKey);
    return params;
  }
}
