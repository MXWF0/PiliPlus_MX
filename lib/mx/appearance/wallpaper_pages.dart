import 'package:material_ui/material_ui.dart';

const wallpaperPages = {
  '/home': '首页',
  '/dynamics': '动态',
  '/mine': '我的',
  '/mall': '会员购',
  '/mallDetail': '商品详情',
  '/setting': '设置',
  '/settingsSearch': '设置搜索',
  '/search': '搜索',
  '/searchResult': '搜索结果',
  '/searchTrending': '搜索热榜',
  '/fav': '收藏夹',
  '/favDetail': '收藏夹详情',
  '/favSearch': '收藏搜索',
  '/createFav': '新建收藏夹',
  '/FavFolderSortPage': '收藏夹排序',
  '/FavSortPage': '收藏内容排序',
  '/history': '历史记录',
  '/historySearch': '历史搜索',
  '/later': '稍后再看',
  '/laterSearch': '稍后再看搜索',
  '/watchStats': '观看统计',
  '/download': '缓存管理',
  '/DownloadingPage': '正在缓存',
  '/DownloadDetailPage': '缓存详情',
  '/DownloadPagePage': '缓存分集',
  '/DownloadSearchPage': '缓存搜索',
  '/subscription': '我的订阅',
  '/subDetail': '订阅详情',
  '/myReply': '我的评论',
  '/replyThread': '楼中楼评论',
  '/mainReply': '评论详情',
  '/ReplySearchPage': '评论搜索',
  '/videoV': '视频详情',
  '/liveRoom': '直播间',
  '/LiveAreaPage': '直播分区',
  '/LiveAreaDetailPage': '直播分区详情',
  '/LiveFollowPage': '关注的主播',
  '/LiveSearchPage': '直播搜索',
  '/hot': '热门独立页',
  '/popularSeries': '每周必看',
  '/popularPrecious': '入站必刷',
  '/PgcIndexPage': '番剧索引',
  '/audio': '音频',
  '/musicDetail': '音乐详情',
  '/MusicRecommendPage': '音乐推荐',
  '/dlna': '投屏',
  '/matchInfo': '赛事详情',
  '/articlePage': '专栏阅读',
  '/articleList': '专栏文集',
  '/webview': '内置浏览器',
  '/dynamicDetail': '动态详情',
  '/dynTopic': '动态话题',
  '/dynTopicRcmd': '推荐话题',
  '/createVote': '发起投票',
  '/member': '个人空间',
  '/memberSearch': '空间搜索',
  '/memberDynamics': '个人动态',
  '/memberGuard': '舰长列表',
  '/MemberCoinArcPage': '投币视频',
  '/MemberLikeArcPage': '点赞视频',
  '/videoWeb': '空间视频',
  '/ssWeb': '空间剧集',
  '/upowerRank': '充电排行',
  '/follow': '关注列表',
  '/followSearch': '关注搜索',
  '/followed': '已关注',
  '/sameFollowing': '共同关注',
  '/FollowTagSortPage': '关注分组排序',
  '/fan': '粉丝列表',
  '/whisper': '消息中心',
  '/whisperDetail': '私信详情',
  '/replyMe': '回复我的',
  '/atMe': '提到我的',
  '/likeMe': '收到的赞',
  '/msgLikeDetail': '点赞详情',
  '/sysMsg': '系统通知',
  '/WhisperSecPage': '其他消息',
  '/WhisperSettingsPage': '消息设置',
  '/WhisperBlockPage': '消息屏蔽',
  '/WhisperLinkSettingPage': '私信链接设置',
  '/ContactPage': '联系人',
  '/loginPage': '登录',
  '/LoginDevicesPage': '登录设备',
  '/editProfile': '编辑资料',
  '/blackListPage': '黑名单',
  '/fansMedal': '粉丝勋章',
  '/bubble': '聊天气泡',
  '/spaceSetting': '空间设置',
  '/colorSetting': '主题颜色',
  '/fontSetting': '字体设置',
  '/displayModeSetting': '屏幕刷新率',
  '/barSetting': '导航栏排序',
  '/danmakuBlock': '弹幕屏蔽',
  '/liveDmBlockPage': '直播弹幕屏蔽',
  '/sponsorBlock': '空降助手',
  '/playSpeedSet': '播放速度',
  '/FullScreenSc': '全屏控件',
  '/logs': '日志',
  '/setting/privacySetting': '隐私设置',
  '/setting/recommendSetting': '推荐流设置',
  '/setting/videoSetting': '音视频设置',
  '/setting/playSetting': '播放器设置',
  '/setting/dmSetting': '弹幕设置',
  '/setting/replySetting': '评论设置',
  '/setting/dynSetting': '动态设置',
  '/setting/styleSetting': '外观设置',
  '/setting/extraSetting': '其它设置',
  '/setting/webdavSetting': 'WebDAV 设置',
  '/setting/about': '关于',
  '/createReserve': '创建预约',
  '/rankList': '排行榜',
  '/liveList': '直播列表',
  '/seriesList': '合集列表',
  '/other': '其他页面',
};

class WallpaperPages extends StatefulWidget {
  const WallpaperPages({super.key, required this.selected});
  final Set<String> selected;

  @override
  State<WallpaperPages> createState() => _WallpaperPagesState();
}

class _WallpaperPagesState extends State<WallpaperPages> {
  late final selected = {...widget.selected};
  String query = '';

  @override
  Widget build(BuildContext context) {
    final pages = wallpaperPages.entries
        .where((e) => e.value.toLowerCase().contains(query))
        .toList();
    return AlertDialog(
      title: Text('生效页面 · ${selected.length}'),
      contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      content: SizedBox(
        width: 400,
        height: MediaQuery.sizeOf(context).height * .56,
        child: Column(
          children: [
            TextField(
              decoration: const InputDecoration(
                hintText: '搜索页面',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => query = v.trim().toLowerCase()),
            ),
            Row(
              children: [
                TextButton(
                  onPressed: () =>
                      setState(() => selected.addAll(pages.map((e) => e.key))),
                  child: Text(query.isEmpty ? '全选' : '全选结果'),
                ),
                TextButton(
                  onPressed: () => setState(
                    () => selected.removeAll(pages.map((e) => e.key)),
                  ),
                  child: const Text('取消全选'),
                ),
              ],
            ),
            Expanded(
              child: ListView.builder(
                key: ValueKey(query),
                itemCount: pages.length,
                itemBuilder: (context, i) {
                  final page = pages[i];
                  return CheckboxListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                    title: Text(page.value),
                    value: selected.contains(page.key),
                    onChanged: (v) => setState(() {
                      if (v!) {
                        selected.add(page.key);
                      } else {
                        selected.remove(page.key);
                      }
                    }),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, selected),
          child: const Text('确定'),
        ),
      ],
    );
  }
}
