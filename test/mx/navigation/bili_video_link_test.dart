import 'package:PiliPlus/mx/navigation/bili_video_link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'video IDs, HTTPS links and app deep links preserve playback parameters',
    () {
      expect(
        BiliVideoLink.parse(' BV1Mc411h7cw '),
        Uri.parse('https://www.bilibili.com/video/BV1Mc411h7cw'),
      );
      expect(
        BiliVideoLink.parse('//m.bilibili.com/video/av170001?p=2&t=12'),
        Uri.parse('https://m.bilibili.com/video/av170001?p=2&t=12'),
      );
      expect(
        BiliVideoLink.parse('bilibili://video/170001?page=1&cid=2900'),
        Uri.parse('bilibili://video/170001?page=1&cid=2900'),
      );
      expect(
        BiliVideoLink.parse('https://www.bilibili.com/bangumi/play/ep1234'),
        isNotNull,
      );
    },
  );

  test('copied share text resolves the URL without swallowing its title', () {
    expect(
      BiliVideoLink.parse('【视频标题】 https://b23.tv/a1B2c3?share=qq。复制打开'),
      Uri.parse('https://b23.tv/a1B2c3?share=qq'),
    );
    expect(
      BiliVideoLink.parse(
        'https://www.bilibili.com/video/BV1Mc411h7cw?t=12 视频标题',
      )?.queryParameters['t'],
      '12',
    );
    expect(
      BiliVideoLink.parse('「https://b23.tv/a1B2c3」'),
      Uri.parse('https://b23.tv/a1B2c3'),
    );
  });

  test('embedded and native player links normalize to playable pages', () {
    final embed = BiliVideoLink.playbackUri(
      Uri.parse(
        'https://player.bilibili.com/player.html?bvid=BV1Mc411h7cw&page=2&t=12',
      ),
    )!;
    expect(embed.host, 'www.bilibili.com');
    expect(embed.path, '/video/BV1Mc411h7cw');
    expect(embed.queryParameters, containsPair('p', '2'));
    expect(embed.queryParameters, containsPair('t', '12'));

    final native = BiliVideoLink.playbackUri(
      Uri.parse('bilibili://video/170001?page=1&cid=2900'),
    )!;
    expect(native.path, '/video/av170001');
    expect(native.queryParameters, containsPair('p', '2'));
    expect(native.queryParameters, containsPair('cid', '2900'));
    expect(
      BiliVideoLink.playbackUri(Uri.parse('bilibili://pgc/season/ep/587'))!
          .path,
      '/bangumi/play/ep587',
    );
    expect(
      BiliVideoLink.playbackUri(
        Uri.parse('https://m.bilibili.com/h5/video/bv1Mc411h7cw/'),
      )!.path,
      '/video/BV1Mc411h7cw',
    );
  });

  test('unrelated and misleading URLs do not open the player', () {
    for (final link in [
      'https://www.bilibili.com.evil.test/video/BV1Mc411h7cw',
      'https://evil.test/video/BV1Mc411h7cw',
      'https://www.bilibili.com@evil.test/video/BV1Mc411h7cw',
      'https://evil.test@www.bilibili.com/video/BV1Mc411h7cw',
      'https://mall.bilibili.com/orderlist.html',
      'https://evil.test/player.html?bvid=BV1Mc411h7cw',
      'https://player.bilibili.com/player.html?aid=bad',
      'bilibili://guest@video/170001',
      'https://b23.tv/',
      'bilibili://login',
    ]) {
      expect(BiliVideoLink.parse(link), isNull, reason: link);
    }
  });
}
