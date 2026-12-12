import 'dart:async';

import 'package:PiliPlus/mx/share/shared_video.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('foreground startup waits for the Android activity signal', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final attached = Completer<void>();
    messenger.setMockMethodCallHandler(SharedVideo.channel, (call) async {
      expect(call.method, 'waitForActivity');
      await attached.future;
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SharedVideo.channel, null),
    );

    var started = false;
    final startup = SharedVideo.waitForActivity().then((_) => started = true);
    await Future<void>.delayed(Duration.zero);
    expect(started, isFalse);
    attached.complete();
    await startup;
    expect(started, isTrue);
  });

  test('share sheet permits only Bilibili HTTPS or HTTP hosts', () {
    for (final valid in [
      'https://www.bilibili.com/video/BV1Xq4y1S7fb',
      'https://m.bilibili.com/bangumi/play/ep32374',
      'http://b23.tv/short',
      'HTTPS://B23.TV/short',
      'https://WWW.BILIBILI.COM/video/BV1Xq4y1S7fb',
    ]) {
      expect(SharedVideo.isBilibili(Uri.parse(valid)), isTrue);
    }
    for (final invalid in [
      'https://bilibili.com.example.com/video/BV1Xq4y1S7fb',
      'https://bilibili.com@example.com/video/BV1Xq4y1S7fb',
      'https://name@www.bilibili.com/video/BV1Xq4y1S7fb',
      'file:///data/local/file',
    ]) {
      expect(SharedVideo.isBilibili(Uri.parse(invalid)), isFalse);
    }
  });

  test('resolves mixed-case hosts and keeps a shared part number', () async {
    final target = await SharedVideo.resolve(
      '分享 HTTPS://B23.TV/short',
      redirect: (url) async {
        expect(url, 'https://b23.tv/short');
        return 'https://WWW.BILIBILI.COM/video/BV1Xq4y1S7fb?p=2';
      },
    );
    expect(target.host, 'www.bilibili.com');
    expect(target.queryParameters['p'], '2');
    expect(
      (await SharedVideo.resolve('BV1Xq4y1S7fb')).path,
      '/video/BV1Xq4y1S7fb',
    );
    final native = await SharedVideo.resolve(
      '分享 bilibili://video/170001?page=1',
    );
    expect(native.path, '/video/av170001');
    expect(native.queryParameters['p'], '2');
  });

  test(
    'a short link cannot resolve to an unrelated host or another short link',
    () async {
      for (final location in [
        'https://bilibili.com.example.org/video/BV1Xq4y1S7fb',
        'https://B23.TV/another',
        'https://www.bilibili.com/',
      ]) {
        await expectLater(
          SharedVideo.resolve(
            'https://B23.TV/short',
            redirect: (_) async => location,
          ),
          throwsA(isA<PlatformException>()),
        );
      }
    },
  );
}
