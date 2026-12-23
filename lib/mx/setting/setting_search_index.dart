import 'dart:io';

import 'package:PiliPlus/models/common/setting_type.dart';
import 'package:PiliPlus/mx/setting/setting_layout_config.dart';
import 'package:PiliPlus/pages/setting/models/model.dart';
import 'package:PiliPlus/utils/storage_key.dart';

enum MxSettingAccountAction { switchAccount, logout }

class MxSettingSearchEntry {
  const MxSettingSearchEntry({
    required this.type,
    required this.key,
    required this.title,
    required this.group,
    this.keywords = '',
    this.model,
    this.route,
    this.accountAction,
  });

  final SettingType type;
  final String key;
  final String title;
  final String group;
  final String keywords;
  final SettingsModel? model;
  final String? route;
  final MxSettingAccountAction? accountAction;

  String get source => '${type.title} › $group';
}

const clearCacheKey = 'about:清除缓存';

const _toolEntries = [
  MxSettingSearchEntry(
    type: .webdavSetting,
    key: 'webdavSetting:地址',
    title: 'WebDAV 配置',
    group: '同步',
    keywords: '服务器 地址 用户 密码 路径 同步 网盘',
  ),
  MxSettingSearchEntry(
    type: .webdavSetting,
    key: 'webdavSetting:备份设置',
    title: 'WebDAV 备份设置',
    group: '同步',
    keywords: '云端 同步 备份 上传 导出',
  ),
  MxSettingSearchEntry(
    type: .webdavSetting,
    key: 'webdavSetting:恢复设置',
    title: 'WebDAV 恢复设置',
    group: '同步',
    keywords: '云端 同步 恢复 还原 导入',
  ),
  MxSettingSearchEntry(
    type: .about,
    key: clearCacheKey,
    title: '清除缓存',
    group: '维护工具',
    keywords: '图片缓存 清缓存 清理缓存 释放空间',
  ),
  MxSettingSearchEntry(
    type: .about,
    key: 'about:清理旧商城静态缓存',
    title: '清理旧商城静态缓存',
    group: '维护工具',
    keywords: '图片缓存 清缓存 会员购 WebView 释放空间',
  ),
  MxSettingSearchEntry(
    type: .about,
    key: 'about:导入/导出设置',
    title: '导入/导出设置',
    group: '维护工具',
    keywords: '本地 备份 恢复 还原',
  ),
  MxSettingSearchEntry(
    type: .about,
    key: 'about:导入/导出登录信息',
    title: '导入/导出登录信息',
    group: '维护工具',
    keywords: '账号 备份 恢复 还原',
  ),
  MxSettingSearchEntry(
    type: .about,
    key: 'about:导入/导出所有数据',
    title: '导入/导出所有数据',
    group: '维护工具',
    keywords: '完整 备份 恢复 还原',
  ),
  MxSettingSearchEntry(
    type: .about,
    key: 'about:重置所有设置',
    title: '重置所有设置',
    group: '维护工具',
    keywords: '恢复默认 清除数据',
  ),
  MxSettingSearchEntry(
    type: .about,
    key: 'about:错误日志',
    title: '错误日志',
    group: '维护工具',
    keywords: '崩溃 诊断 调试 log',
  ),
  MxSettingSearchEntry(
    type: .about,
    key: 'about:检查 MX 版更新',
    title: '检查 MX 版更新',
    group: '维护工具',
    keywords: '版本 下载 升级 检查更新',
  ),
  MxSettingSearchEntry(
    type: .about,
    key: 'about:查看原版发布',
    title: '查看原版发布',
    group: '维护工具',
    keywords: '原版 上游 版本 更新 下载',
  ),
  MxSettingSearchEntry(
    type: .privacySetting,
    key: 'account:switch',
    title: '切换账号',
    group: '账号操作',
    keywords: '登录 添加账号 切换账户',
    accountAction: .switchAccount,
  ),
  MxSettingSearchEntry(
    type: .privacySetting,
    key: 'account:logout',
    title: '退出登录',
    group: '账号操作',
    keywords: '退出账号 登出 注销 切换账户',
    accountAction: .logout,
  ),
];

// The parent key keeps secondary results subject to the same platform checks.
const _childEntries = <(String, MxSettingSearchEntry)>[
  (
    'styleSetting:应用主题',
    MxSettingSearchEntry(
      type: .styleSetting,
      key: 'colorSetting:调色板风格',
      title: '调色板风格',
      group: '主题与配色',
      keywords: '主题 配色 色板 色彩',
      route: '/colorSetting',
    ),
  ),
  (
    'styleSetting:应用主题',
    MxSettingSearchEntry(
      type: .styleSetting,
      key: 'colorSetting:动态取色',
      title: '动态取色',
      group: '主题与配色',
      keywords: '动态配色 系统颜色 壁纸颜色',
      route: '/colorSetting',
    ),
  ),
  (
    'styleSetting:应用主题',
    MxSettingSearchEntry(
      type: .styleSetting,
      key: 'colorSetting:柔和动态色',
      title: '柔和动态色',
      group: '主题与配色',
      keywords: '柔和色 主题颜色 饱和度',
      route: '/colorSetting',
    ),
  ),
  (
    'styleSetting:应用主题',
    MxSettingSearchEntry(
      type: .styleSetting,
      key: 'colorSetting:高级材质',
      title: '高级材质',
      group: '主题与配色',
      keywords: '磨砂 acrylic 毛玻璃 半透明 模糊',
      route: '/colorSetting',
    ),
  ),
  (
    'styleSetting:应用主题',
    MxSettingSearchEntry(
      type: .styleSetting,
      key: 'colorSetting:液态玻璃',
      title: '液态玻璃',
      group: '主题与配色',
      keywords: '高级材质 折射 高光 亚克力 liquid glass',
      route: '/colorSetting',
    ),
  ),
  (
    'styleSetting:应用主题',
    MxSettingSearchEntry(
      type: .styleSetting,
      key: 'colorSetting:材质不透明度',
      title: '材质不透明度',
      group: '主题与配色',
      keywords: '高级材质 毛玻璃 半透明 透明度 磨砂 通透度',
      route: '/colorSetting',
    ),
  ),
  (
    'styleSetting:应用主题',
    MxSettingSearchEntry(
      type: .styleSetting,
      key: 'colorSetting:模糊半径',
      title: '模糊半径',
      group: '主题与配色',
      keywords: '高级材质 毛玻璃 模糊 高斯模糊 磨砂 亚克力 强度',
      route: '/colorSetting',
    ),
  ),
  (
    'styleSetting:App字体设置',
    MxSettingSearchEntry(
      type: .styleSetting,
      key: 'fontSetting:字号',
      title: '字体缩放',
      group: '主题与配色',
      keywords: '字号 文字大小 字体大小 大字',
      route: '/fontSetting',
    ),
  ),
  (
    'playSetting:倍速设置',
    MxSettingSearchEntry(
      type: .playSetting,
      key: 'playSpeedSet:动态长按倍速',
      title: '长按倍速',
      group: '核心播放',
      keywords: '动态长按倍速 默认长按倍速 二倍速 2x',
      route: '/playSpeedSet',
    ),
  ),
  (
    SettingBoxKey.enableSponsorBlock,
    MxSettingSearchEntry(
      type: .extraSetting,
      key: 'sponsorBlock:配置',
      title: '空降助手配置',
      group: '增强与效率',
      keywords: 'sponsorblock 跳过 片头 片尾 广告',
      route: '/sponsorBlock',
    ),
  ),
  (
    'playSetting:全屏 SuperChat 设置',
    MxSettingSearchEntry(
      type: .playSetting,
      key: 'fullScreenSC:设置',
      title: '全屏 SC 样式',
      group: '字幕直播',
      keywords: '全屏SC superchat 醒目留言 大小 不透明度 缩放',
      route: '/FullScreenSc',
    ),
  ),
  (
    'styleSetting:屏幕帧率',
    MxSettingSearchEntry(
      type: .styleSetting,
      key: 'displayModeSetting:设置',
      title: '刷新率与显示模式',
      group: '微调进阶',
      keywords: '屏幕帧率 高刷 刷新率 60hz 90hz 120hz',
      route: '/displayModeSetting',
    ),
  ),
];

const settingSearchSuggestions = [
  '夜间模式',
  '画质',
  '倍速',
  '画中画',
  '清除缓存',
  '备份',
  'mpv',
];

const _synonyms = [
  ['夜间', '夜间模式', '暗黑', '暗黑模式', '深色', '黑夜', 'dark', '纯黑'],
  ['高刷', '刷新率', '帧率', '120', '120hz', '高刷新率'],
  ['小窗', 'pip', '画中画'],
  ['备份', '导出', 'backup'],
  ['恢复', '还原', '导入', 'restore'],
  ['清缓存', '清除缓存', '清理缓存', '释放空间'],
  ['mpv', '缓冲', 'buffer'],
  ['倍速', '播放速度', '变速'],
  ['画质', '分辨率', '清晰度'],
];

class MxSettingSearchIndex {
  MxSettingSearchIndex(Map<SettingType, List<SettingsModel>> pages) {
    final modelEntries = [
      for (final type in pages.keys)
        for (final group in groupSettings(type, pages[type]!))
          for (final item in group.items)
            MxSettingSearchEntry(
              type: type,
              key: settingKey(type, item),
              title: item.effectiveTitle,
              group: group.spec.title,
              model: item,
              keywords: [
                ?item.subtitle,
                if (type == .recommendSetting && item is WidgetSettingModel)
                  '首页 个性推荐筛选 推荐流 通用过滤',
                if (item.title == '首页视频菜单') '三点 更多 收藏 分享 离线缓存 稍后再看 排序 自定义',
                if (item.title == '下拉刷新视频数量') '首页 下滑刷新 推荐数量 条数 双数 偶数',
                if (item.title == '自定义背景') '壁纸 背景颜色 亮暗 纯色 图片 生效页面',
                if (item.title == '底栏显示内容') '底部导航栏 仅图标 仅文字 图文',
                if (item.title == '隐藏 BV 号') 'BV号 隐藏BV号 BVID 视频编号',
                if (item.title == '隐藏 AV 号') 'AV号 隐藏AV号 AVID 视频编号',
                if (item.title == '最低播放量') '播放次数 播放数',
                if (item.title == '最近发布') '发布时间',
                if (item.title == '去个性化搜索') '匿名搜索 游客搜索 隐私 偏好 未登录',
                if (item.title == '打开受支持的链接') '外部跳转 Bilibili b23.tv 默认打开 链接关联',
                if (item.title == '硬解失败自动切软解') '解码器 容灾 硬件加速 hwdec',
                if (item.title == '卡顿自动切备用线路') '断流 CDN 容灾 直播 缓冲',
                if (item.title == '预加载下一集')
                  '连播预取 自动连播 多P 合集 番剧 稍后再看 nextEpisodePrefetch',
                if (item.title == '稍后再看面板允许操作视频') '播放列表 面板 触控 手势 暂停 快进 触摸',
                if (item.title == '全屏动态刷新率')
                  'LTPO 匹配 视频帧率 刷新率 24 30 60 adaptiveVideoRefresh',
                if (item.title == 'HDR 输出' || item.title == 'HDR 测试')
                  '高动态范围 广色域 PQ HLG tone-mapping hdrPreset',
                if (item.title == '启用本地观影统计' || item.title == '观影统计')
                  '时间轴 回顾 观影时长 观看时长 观看记录 观影习惯 隐私',
                if (item.title == '双语字幕') '主字幕 副字幕 双轨 subtitleSecondaryAbove',
                if (item.title == '同类弹幕屏蔽')
                  '屏蔽同类变体 弹幕拉黑 本地规则 danmakuVariantRules',
                if (item.title == '自动低延迟追帧') '直播积压 追帧 加速 1.25 autoLiveCatchUp',
                if (item.title == '字幕时间微调') '字幕偏移 字幕延迟 sub-delay subtitleDelay',
                if (item.title == '智能折叠') '合并 相似 去重 复读',
                if (item.title == '全屏控件') '播放设置 控制栏 发弹幕 自定义 位置布局 实时预览 编辑播放器 截图 截取视频帧 右上 左下右下 fullscreenBottomControls fullscreenControlPositions fullscreenQuickActions',
                if (item.title == '精选弹幕') '弹幕过滤 高赞 VIP 精选模式',
                if (item.title == '下载策略') '仅 Wi-Fi 下载 流量 并发数 限速 downloadWifiOnly downloadConcurrency downloadRateLimit',
                if (item is SplitModel) ?item.normalModel.subtitle,
                if (item is PopupModel)
                  ...item.items.map((option) => option.label),
              ].join(' '),
            ),
    ];
    final keys = modelEntries.map((entry) => entry.key).toSet();
    entries = [
      ...modelEntries,
      for (final tool in _toolEntries)
        if (tool.key != 'about:清理旧商城静态缓存' || Platform.isAndroid) tool,
      for (final (parent, child) in _childEntries)
        if (keys.contains(parent) &&
            (child.key != 'colorSetting:动态取色' || !Platform.isIOS))
          child,
    ];
  }

  late final List<MxSettingSearchEntry> entries;
  static final _wordBreak = RegExp(r'\s+');
  late final _searchEntries = [
    for (final entry in entries)
      (
        entry: entry,
        title: entry.title.toLowerCase(),
        text: '${entry.source} ${entry.keywords}'.toLowerCase(),
      ),
  ];

  List<MxSettingSearchEntry> search(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return const [];
    final words = normalized.split(_wordBreak);
    final variants = [
      for (final word in words)
        _synonyms.firstWhere(
          (group) => group.contains(word),
          orElse: () => [word],
        ),
    ];
    final matches = <(int, int, MxSettingSearchEntry)>[];
    for (final (position, (:entry, :title, :text)) in _searchEntries.indexed) {
      var score = title == normalized
          ? 30
          : title.contains(normalized)
          ? 12
          : 0;
      for (final (index, options) in variants.indexed) {
        if (title.contains(words[index])) {
          score += 6;
        } else if (options.any(title.contains)) {
          score += 3;
        } else if (options.any(text.contains)) {
          score++;
        } else {
          score = -1;
          break;
        }
      }
      if (score >= 0) matches.add((score, position, entry));
    }
    matches.sort((a, b) {
      final byScore = b.$1.compareTo(a.$1);
      return byScore != 0 ? byScore : a.$2.compareTo(b.$2);
    });
    return [for (final match in matches) match.$3];
  }
}
