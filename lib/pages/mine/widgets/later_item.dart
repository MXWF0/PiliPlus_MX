import 'package:PiliPlus/models_new/later/list.dart';
import 'package:PiliPlus/mx/mine/collection_cover.dart';
import 'package:PiliPlus/mx/player/watch_later_playback.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:material_ui/material_ui.dart';

class MineLaterItem extends StatefulWidget {
  const MineLaterItem({
    super.key,
    required this.item,
    required this.playlistCount,
    required this.onPop,
  });

  final LaterItemModel item;
  final int? playlistCount;
  final VoidCallback onPop;

  @override
  State<MineLaterItem> createState() => _MineLaterItemState();
}

class _MineLaterItemState extends State<MineLaterItem> {
  late final _cover = CollectionCoverAnchor(Utils.makeHeroTag(widget.item.aid));
  bool _opening = false;

  Future<void> _open() async {
    if (_opening) return;
    _opening = true;
    final item = widget.item;
    try {
      await openWatchLaterVideo(
        item,
        arguments: watchLaterPlaybackArguments(
          playAll: Pref.enablePlayAll,
          mid: Accounts.main.mid,
          count: widget.playlistCount,
          aid: item.aid,
        ),
        coverTransition: item.cid == null
            ? null
            : _cover.videoMotion(context, item.pic, item.dimension),
      );
      if (mounted) widget.onPop();
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return GestureDetector(
      onTap: _open,
      behavior: .opaque,
      child: Column(
        crossAxisAlignment: .start,
        children: [
          Stack(
            clipBehavior: .none,
            children: [
              _cover.thumbnail(
                context,
                url: item.pic,
                width: 180,
                height: 110,
              ),
              ?item.label,
              ...item.progressIndicator(ColorScheme.of(context)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            ' ${item.title}',
            maxLines: 2,
            overflow: .ellipsis,
            style: const TextStyle(height: 1.42, letterSpacing: 0.3),
          ),
        ],
      ),
    );
  }
}
