import 'package:PiliPlus/http/search.dart';
import 'package:PiliPlus/http/user.dart';
import 'package:PiliPlus/http/video.dart';
import 'package:PiliPlus/models/common/video/base_quality.dart';
import 'package:PiliPlus/mx/navigation/bili_video_link.dart';
import 'package:PiliPlus/services/download/download_service.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/id_utils.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/url_utils.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

class SharedVideo {
  static const channel = MethodChannel('com.example.piliplus/share');
  static Future<void> waitForActivity() =>
      channel.invokeMethod<void>('waitForActivity');
  static final _episode = RegExp(r'^(ep|ss)(\d+)$');

  static bool isBilibili(Uri uri) =>
      uri.userInfo.isEmpty &&
      (uri.scheme == 'https' || uri.scheme == 'http') &&
      (BiliVideoLink.isBilibiliHost(uri.host.toLowerCase()) ||
          uri.host.toLowerCase() == 'b23.tv');

  static Future<Uri> resolve(
    String text, {
    Future<String?> Function(String) redirect = UrlUtils.parseRedirectUrl,
  }) async {
    final parsed = BiliVideoLink.parse(text);
    final link = parsed == null ? null : BiliVideoLink.playbackUri(parsed);
    if (link == null) {
      throw PlatformException(code: 'link', message: '仅支持 B 站视频');
    }
    if (link.host.toLowerCase() != 'b23.tv') return link;
    final resolved = await redirect(link.toString());
    final target = resolved == null ? null : Uri.tryParse(resolved);
    final video = target == null ? null : BiliVideoLink.playbackUri(target);
    if (video == null || video.host == 'b23.tv') {
      throw PlatformException(code: 'link', message: '无法解析短链接');
    }
    return video;
  }

  static void install() {
    channel.setMethodCallHandler((call) async {
      if (call.method != 'cache' && call.method != 'later') {
        throw MissingPluginException(call.method);
      }
      final shared = call.arguments;
      if (shared is! String) {
        throw PlatformException(code: 'link', message: '无法识别分享链接');
      }
      final link = await resolve(shared);
      final later = call.method == 'later';
      if (later && !Accounts.main.isLogin) {
        throw PlatformException(code: 'account', message: '请先登录 PiliPlus');
      }
      final path = link.pathSegments.where((part) => part.isNotEmpty).toList();
      if (path.last case final id
          when IdUtils.avRegexExact.hasMatch(id) ||
              IdUtils.bvRegexExact.hasMatch(id)) {
        final media = IdUtils.matchAvorBv(input: id);
        if (media.isNotEmpty) {
          final bvid = media.bv ?? IdUtils.av2bv(media.av!);
          if (later) return _addLater(bvid);
          final detail = (await VideoHttp.videoIntro(bvid: bvid)).dataOrNull;
          final pages = detail?.pages;
          final part = int.tryParse(link.queryParameters['p'] ?? '') ?? 1;
          if (pages == null || part < 1 || part > pages.length) {
            throw PlatformException(code: 'media', message: '没有可缓存的分 P');
          }
          final downloads = Get.find<DownloadService>();
          await downloads.waitForInitialization;
          return _downloadResult(
            await downloads.downloadVideo(
              page: pages[part - 1],
              videoDetail: detail,
              videoQuality: VideoQuality.fromCode(Pref.defaultVideoQa),
              audioQuality: AudioQuality.fromCode(Pref.defaultAudioQa),
              background: true,
            ),
          );
        }
      } else if (path case ['bangumi', 'play', final id, ...]) {
        if (_episode.firstMatch(id) case final match?) {
          final number = int.parse(match.group(2)!);
          final epId = match.group(1) == 'ep' ? number : null;
          final result = await SearchHttp.pgcInfo(
            epId: epId,
            seasonId: epId == null ? number : null,
          );
          final season = result.dataOrNull;
          if (season != null) {
            final (episode, _) = season.findEpisode(epId);
            if (episode != null) {
              if (later) {
                return _addLater(episode.bvid ?? IdUtils.av2bv(episode.aid!));
              }
              final downloads = Get.find<DownloadService>();
              await downloads.waitForInitialization;
              return _downloadResult(
                await downloads.downloadBangumi(
                  index: season.episodes?.indexOf(episode) ?? 0,
                  pgcItem: season,
                  episode: episode,
                  quality: VideoQuality.fromCode(Pref.defaultVideoQa),
                  audioQuality: AudioQuality.fromCode(Pref.defaultAudioQa),
                  background: true,
                ),
              );
            }
          }
        }
      }
      throw PlatformException(code: 'media', message: '未找到可处理的视频');
    });
  }

  static Future<String> _addLater(String bvid) async {
    final result = await UserHttp.toViewLater(bvid: bvid, showToast: false);
    if (!result.isSuccess) {
      throw PlatformException(code: 'later', message: result.toString());
    }
    return '已加入稍后再看';
  }

  static String _downloadResult(bool queued) {
    if (!queued) {
      throw PlatformException(code: 'cache', message: '无法创建缓存任务');
    }
    return '缓存任务已提交';
  }
}
