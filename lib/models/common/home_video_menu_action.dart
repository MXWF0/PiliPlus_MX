enum HomeVideoMenuAction {
  copyLink('复制链接'),
  watchLater('加入稍后再看'),
  favorite('加入收藏'),
  share('分享'),
  download('缓存'),
  aiSummary('AI总结'),
  dislike('不感兴趣'),
  block('拉黑 UP 主');

  const HomeVideoMenuAction(this.label);

  final String label;
}
