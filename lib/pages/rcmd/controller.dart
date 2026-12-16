import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io' show Platform;

import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/video.dart';
import 'package:PiliPlus/models/common/rcmd_source.dart';
import 'package:PiliPlus/models/model_rec_video_item.dart';
import 'package:PiliPlus/mx/config/config_bus.dart';
import 'package:PiliPlus/mx/feeds/recommendation_rules.dart';
import 'package:PiliPlus/mx/feeds/recommendation_snapshot.dart';
import 'package:PiliPlus/pages/common/common_controller.dart'
    show RefreshImplMixin;
import 'package:PiliPlus/pages/common/common_list_controller.dart';
import 'package:PiliPlus/utils/extension/scroll_controller_ext.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

class RcmdController extends CommonListController with RefreshImplMixin {
  @override
  Object? get dataScope => Accounts.main;

  late bool enableSaveLastData = Pref.enableSaveLastData;

  /// 可在设置页切换后立即生效，无需重启
  RcmdSource rcmdSource = Pref.rcmdSource;

  int? lastRefreshAt;
  late bool savedRcmdTip = Pref.savedRcmdTip;
  bool _usingSnapshot = false;
  Future<void>? _snapshotRequest;
  Future<void>? _scrollLoad;
  Future<void>? _feedQuery;
  Future<void>? _pullRefresh;
  int _requestIndex = 0;
  int _feedRevision = 0;
  final _freshRecommendations = Rxn<List<dynamic>>();
  bool get hasFreshRecommendations => _freshRecommendations.value != null;
  final filterWarning = false.obs;
  final _filterRevision = MxConfigBus.instance.revision(.recommendationRules);
  RecommendationRules _rules = Pref.recommendationRules;
  static const _warningRatio = .8;

  PersonalRecommendationFilter _personalFilter() =>
      PersonalRecommendationFilter(
        _rules,
        app: rcmdSource == .app,
        now: DateTime.now(),
      );

  void _rulesChanged() {
    final previous = _rules;
    _rules = Pref.recommendationRules;
    if (previous.signature != _rules.signature) {
      unawaited(onReload());
    } else if (!_rules.warnWhenStrict) {
      filterWarning.value = false;
    }
  }

  String get _snapshotScope =>
      '${Accounts.main.mid}:${Accounts.get(.recommend).mid}:${rcmdSource.name}';

  @override
  bool get isEnd => false;

  @override
  void onInit() {
    super.onInit();
    _filterRevision.addListener(_rulesChanged);
    page = 0;
    if (Platform.isAndroid && _restoreSnapshot()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!isClosed && _usingSnapshot) unawaited(queryData());
      });
    } else {
      queryData();
    }
  }

  @override
  void onClose() {
    _filterRevision.removeListener(_rulesChanged);
    super.onClose();
  }

  bool _restoreSnapshot() {
    final items = RecommendationSnapshot.decode(
      GStorage.localCache.get(LocalCacheKey.recommendationSnapshot),
      _snapshotScope,
      now: DateTime.now(),
    );
    if (items == null) return false;
    try {
      final decode = rcmdSource == .app
          ? VideoHttp.decodeAppRecommendation
          : VideoHttp.decodeWebRecommendation;
      final filter = _personalFilter();
      final videos = items
          .map(decode)
          .nonNulls
          .where((video) => !filter.blocks(video))
          .toList();
      if (videos.isEmpty) return false;
      applySnapshot(videos);
      return true;
    } on TypeError catch (error) {
      developer.log('Invalid recommendation snapshot item', error: error);
      return false;
    } on FormatException catch (error) {
      developer.log('Invalid recommendation snapshot item', error: error);
      return false;
    }
  }

  @visibleForTesting
  void applySnapshot(List<dynamic> videos) {
    _usingSnapshot = true;
    loadingState.value = Success(videos);
  }

  @override
  Future<void> queryData([bool isRefresh = true]) {
    if (isClosed || isLoading || (!isRefresh && _pullRefresh != null)) {
      return _feedQuery ?? Future<void>.value();
    }
    final request = _queryFeed(isRefresh);
    _feedQuery = request;
    return request.whenComplete(() {
      if (identical(_feedQuery, request)) _feedQuery = null;
    });
  }

  Future<void> _queryFeed(bool isRefresh) {
    if (!isRefresh || !_usingSnapshot || isClosed) {
      return super.queryData(isRefresh);
    }
    return _snapshotRequest ??= _refreshSnapshot();
  }

  Future<void> _refreshSnapshot() async {
    final scope = dataScope;
    try {
      await super.queryData();
    } catch (error, stack) {
      developer.log(
        'Failed to refresh recommendation snapshot',
        error: error,
        stackTrace: stack,
      );
      if (!isClosed && _usingSnapshot && identical(scope, dataScope)) {
        refreshError.value = const Error('推荐刷新失败，请重试');
      }
    } finally {
      if (!isClosed && identical(scope, dataScope)) {
        if (_usingSnapshot && refreshError.value != null) page = 0;
        _usingSnapshot = false;
        _snapshotRequest = null;
      }
    }
  }

  @override
  Future<LoadingState> customGetData() async {
    final scope = _snapshotScope;
    final revision = _feedRevision;
    final source = rcmdSource;
    final filter = _personalFilter();
    void saveSnapshot(List<Map<String, dynamic>> items) {
      if (isClosed || scope != _snapshotScope || revision != _feedRevision) {
        return;
      }
      final encoded = RecommendationSnapshot.encode(
        scope,
        items,
        now: DateTime.now(),
      );
      unawaited(
        GStorage.localCache
            .put(LocalCacheKey.recommendationSnapshot, encoded)
            .onError(
              (error, stack) => developer.log(
                'Failed to persist recommendations',
                error: error,
                stackTrace: stack,
              ),
            ),
      );
    }

    var total = 0;
    var excluded = 0;
    void onFiltered(int count, int removed) {
      total += count;
      excluded += removed;
      if (isClosed || scope != _snapshotScope || revision != _feedRevision) {
        return;
      }
      filterWarning.value =
          _rules.warnWhenStrict &&
          total >= 5 &&
          excluded >= total * _warningRatio;
    }

    Future<LoadingState<List<dynamic>>> fetch(
      bool pullToRefresh,
      void Function(List<Map<String, dynamic>>)? snapshot,
    ) {
      final requestIndex = _requestIndex++;
      return switch (source) {
        RcmdSource.app => VideoHttp.rcmdVideoListApp(
          freshIdx: requestIndex,
          pullToRefresh: pullToRefresh,
          onSnapshot: snapshot,
          personalFilter: filter,
          onFiltered: onFiltered,
        ),
        // 桌面端：与官方 Windows 客户端一致，每次请求 30 条
        RcmdSource.desktop => VideoHttp.rcmdVideoList(
          freshIdx: requestIndex,
          pullToRefresh: pullToRefresh,
          ps: 30,
          desktop: true,
          onSnapshot: snapshot,
          personalFilter: filter,
          onFiltered: onFiltered,
        ),
        RcmdSource.web => VideoHttp.rcmdVideoList(
          freshIdx: requestIndex,
          pullToRefresh: pullToRefresh,
          ps: 20,
          onSnapshot: snapshot,
          personalFilter: filter,
          onFiltered: onFiltered,
        ),
      };
    }

    final save = Platform.isAndroid && page == 0;
    final pullToRefresh =
        page == 0 && _requestIndex > 0 && _pullRefresh != null;
    if (!pullToRefresh) {
      final snapshot = save ? saveSnapshot : null;
      final result = await fetch(false, snapshot);
      if (page == 0 &&
          result.dataOrNull?.isEmpty == true &&
          excluded > 0 &&
          !isClosed &&
          scope == _snapshotScope &&
          revision == _feedRevision) {
        return fetch(false, snapshot);
      }
      return result;
    }

    final shown = loadingState.value.dataOrNull;
    final seen = shown?.map(_recommendationId).toSet() ?? <Object?>{};
    final target = Pref.homeRefreshCount;
    final fresh = <dynamic>[];
    final snapshot = <Map<String, dynamic>>[];
    // Bound the number of extra pages even with very strict filters.
    final attempts = target > 20 ? 5 : 3;
    for (var attempt = 0; attempt < attempts; attempt++) {
      List<Map<String, dynamic>>? raw;
      final result = await fetch(
        attempt == 0,
        save ? (items) => raw = items : null,
      );
      if (isClosed || scope != _snapshotScope || revision != _feedRevision) {
        return result;
      }
      if (!result.isSuccess) return result;
      for (final (index, card) in result.data.indexed) {
        if (!seen.add(_recommendationId(card))) continue;
        fresh.add(card);
        if (raw != null) snapshot.add(raw![index]);
        if (fresh.length == target) break;
      }
      if (fresh.isNotEmpty && fresh.length >= target) break;
    }
    if (target != 0 && fresh.length.isOdd) fresh.removeLast();
    if (fresh.isNotEmpty) {
      if (save) saveSnapshot(snapshot.take(fresh.length).toList());
      return Success(fresh);
    }
    return excluded > 0
        ? const Error('暂时没有符合筛选条件的新推荐')
        : const Error('暂时没有新的推荐，请稍后再试');
  }

  @override
  bool customHandleResponse(bool isRefresh, Success response) {
    if (!isRefresh && loadingState.value.dataOrNull != null) {
      _appendRecommendations(response.response as List<dynamic>);
      return true;
    }
    if (!isRefresh || !_usingSnapshot) return false;
    final fresh = response.response as List<dynamic>;
    if (fresh.isEmpty) {
      refreshError.value = const Error('暂时没有新推荐，请重试');
      return true;
    }
    if (scrollController.hasClients &&
        (scrollController.offset > 0 ||
            scrollController.position.isScrollingNotifier.value)) {
      _freshRecommendations.value = fresh;
    } else {
      _usingSnapshot = false;
      loadingState.value = Success(fresh);
    }
    return true;
  }

  void showFreshRecommendations() {
    final fresh = _freshRecommendations.value;
    if (fresh == null) return;
    _feedRevision++;
    scrollController.jumpToTop();
    lastRefreshAt = null;
    _usingSnapshot = false;
    _freshRecommendations.value = null;
    loadingState.value = Success(fresh);
  }

  @override
  Future<void> onLoadMore() async {
    // The last card may request more from its builder.
    final scope = dataScope;
    await Future<void>.value();
    if (_usingSnapshot && !isClosed && identical(scope, dataScope)) {
      await queryData();
    }
    await Future<void>.value(_snapshotRequest);
    if (isClosed ||
        !identical(scope, dataScope) ||
        _usingSnapshot ||
        isLoading) {
      return;
    }
    if (_freshRecommendations.value case final fresh?) {
      _freshRecommendations.value = null;
      _appendRecommendations(fresh);
    }
    if (page == 0) refreshError.value = null;
    await super.onLoadMore();
  }

  Future<void> loadMoreFromScroll() {
    if (_pullRefresh != null) return Future<void>.value();
    return _scrollLoad ??= _loadMoreFromScroll().whenComplete(() {
      _scrollLoad = null;
    });
  }

  Future<void> _loadMoreFromScroll() async {
    final initialCount = loadingState.value.dataOrNull?.length ?? 0;
    if (initialCount == 0) return;
    final scope = dataScope;
    final source = rcmdSource;
    final revision = _feedRevision;
    // A filtered page can contain very few cards. Fetch a bounded batch so
    // swiping further remains productive without looping on an empty feed.
    for (var request = 0; request < 3; request++) {
      final previousPage = page;
      await onLoadMore();
      if (isClosed ||
          !identical(scope, dataScope) ||
          source != rcmdSource ||
          revision != _feedRevision ||
          page <= previousPage ||
          (loadingState.value.dataOrNull?.length ?? 0) - initialCount >= 12) {
        break;
      }
    }
  }

  void _appendRecommendations(List<dynamic> fresh) {
    final displayed = loadingState.value.dataOrNull!;
    final seen = displayed.map(_recommendationId).toSet();
    final added = fresh
        .where((item) => seen.add(_recommendationId(item)))
        .toList();
    if (added.isNotEmpty) {
      loadingState.value = Success([...displayed, ...added]);
    }
  }

  static Object? _recommendationId(dynamic item) =>
      item is BaseRcmdVideoItemModel
      ? (item.goto, item.aid ?? item.param ?? item.bvid ?? item.uri ?? item)
      : item;

  @override
  Future<void> onReload() {
    _feedRevision++;
    filterWarning.value = false;
    lastRefreshAt = null;
    _usingSnapshot = false;
    _snapshotRequest = null;
    _requestIndex = 0;
    _feedQuery = null;
    _pullRefresh = null;
    _freshRecommendations.value = null;
    return super.onReload();
  }

  @override
  void handleListResponse(List dataList) {
    if (page != 0) return;
    lastRefreshAt = null;
    if (enableSaveLastData) {
      if (loadingState.value case Success(:final response)) {
        if (response != null && response.isNotEmpty) {
          if (savedRcmdTip) {
            lastRefreshAt = dataList.length;
          }
          if (response.length > 200) {
            dataList.addAll(response.take(50));
          } else {
            dataList.addAll(response);
          }
        }
      }
    }
  }

  @override
  Future<void> onRefresh() {
    if (isClosed) return Future<void>.value();
    if (_pullRefresh case final pending?) return pending;
    final revision = ++_feedRevision;
    late final Future<void> refresh;
    refresh = _refreshRecommendations(revision).whenComplete(() {
      if (identical(_pullRefresh, refresh)) _pullRefresh = null;
    });
    return _pullRefresh = refresh;
  }

  Future<void> _refreshRecommendations(int revision) async {
    final scope = dataScope;
    await Future<void>.value(_scrollLoad ?? _feedQuery);
    if (isClosed || revision != _feedRevision || !identical(scope, dataScope)) {
      return;
    }
    if (hasFreshRecommendations && Pref.homeRefreshCount == 0) {
      showFreshRecommendations();
      return;
    }
    _freshRecommendations.value = null;
    page = 0;
    isEnd = false;
    await queryData();
  }

  void toTopAndRefresh() {
    scrollController.jumpToTop();
    showRefresh();
  }
}
