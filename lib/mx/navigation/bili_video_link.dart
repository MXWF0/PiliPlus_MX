import 'package:PiliPlus/utils/id_utils.dart';

abstract final class BiliVideoLink {
  static final _sharedUrl = RegExp(
    r'''(?:https?://|bilibili://)[^\s<>"'，。！？、）】「」]+''',
    caseSensitive: false,
  );
  static final _episode = RegExp(r'^(?:ep|ss)[1-9]\d*$');
  static final _trailingPunctuation = RegExp(r'[)\].,!，。！？、）】」]+$');

  static bool isBilibiliHost(String host) =>
      host == 'bilibili.com' || host.endsWith('.bilibili.com');

  static String? _videoId(String? id) {
    if (id == null) return null;
    if (IdUtils.bvRegexExact.hasMatch(id)) return 'BV${id.substring(2)}';
    if (IdUtils.avRegexExact.hasMatch(id)) {
      final aid = int.tryParse(id.substring(2));
      if (aid != null && aid > 0) return 'av$aid';
    }
    return null;
  }

  static bool isVideo(Uri uri) => playbackUri(uri) != null;

  /// Maps player URLs and app schemes onto the corresponding video page.
  static Uri? playbackUri(Uri uri) {
    if (uri.userInfo.isNotEmpty) return null;
    final path = uri.pathSegments.where((part) => part.isNotEmpty).toList();
    if (uri.scheme == 'bilibili') {
      final videoPath = switch ((uri.host, path)) {
        ('video', [final id]) => switch (_videoId(id) ?? _videoId('av$id')) {
          final video? => '/video/$video',
          null => null,
        },
        ('pgc' || 'bangumi', ['season', final id])
            when IdUtils.digitOnlyRegExp.hasMatch(id) =>
          '/bangumi/play/ss$id',
        ('pgc', ['season', 'ep', final id])
            when IdUtils.digitOnlyRegExp.hasMatch(id) =>
          '/bangumi/play/ep$id',
        _ => null,
      };
      if (videoPath == null) return null;
      final query = {...uri.queryParameters};
      final page = int.tryParse(query['page'] ?? '');
      if (!query.containsKey('p') && page != null && page >= 0) {
        query['p'] = '${page + 1}';
      }
      return Uri.https(
        'www.bilibili.com',
        videoPath,
        query.isEmpty ? null : query,
      );
    }
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    if (uri.host == 'b23.tv') return path.isEmpty ? null : uri;
    if (!isBilibiliHost(uri.host)) return null;

    final query = uri.queryParameters;
    if ((uri.host == 'player.bilibili.com' && uri.path == '/player.html') ||
        uri.path == '/blackboard/html5player.html') {
      final id = _videoId(query['bvid']) ?? _videoId('av${query['aid']}');
      if (id == null) return null;
      return uri.replace(
        host: 'www.bilibili.com',
        path: '/video/$id',
        queryParameters: {
          ...query,
          if (!query.containsKey('p') && query.containsKey('page'))
            'p': query['page']!,
        },
      );
    }
    return switch (path) {
      ['video', final id] ||
      ['h5' || 'mobile' || 'v', 'video', final id] ||
      [final id] => switch (_videoId(id)) {
        final video? => uri.replace(path: '/video/$video'),
        null => null,
      },
      ['bangumi' || 'cheese', 'play', final id] when _episode.hasMatch(id) =>
        uri,
      _ => null,
    };
  }

  static Uri? parse(String input) {
    final text = input.trim().replaceFirst(_trailingPunctuation, '');
    if (text.isEmpty) return null;
    if (_videoId(text) case final id?) {
      return Uri.https('www.bilibili.com', '/video/$id');
    }
    final direct = Uri.tryParse(
      text.startsWith('//')
          ? 'https:$text'
          : text.contains('://')
          ? text
          : 'https://$text',
    );
    if (!text.contains(RegExp(r'\s')) && direct != null && isVideo(direct)) {
      return direct;
    }
    for (final match in _sharedUrl.allMatches(text)) {
      final uri = Uri.tryParse(
        match.group(0)!.replaceFirst(_trailingPunctuation, ''),
      );
      if (uri != null && isVideo(uri)) return uri;
    }
    return null;
  }
}
