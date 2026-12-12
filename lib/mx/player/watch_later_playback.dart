import 'package:PiliPlus/common/widgets/motion/cover_motion.dart';
import 'package:PiliPlus/http/search.dart';
import 'package:PiliPlus/models/common/video/source_type.dart';
import 'package:PiliPlus/models_new/later/list.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';

Map<String, Object?> watchLaterPlaybackArguments({
  required bool playAll,
  required int mid,
  required int? count,
  required int? aid,
  bool asc = false,
  bool fromCurrent = true,
}) => playAll
    ? {
        'sourceType': SourceType.watchLater,
        'favTitle': '稍后再看',
        'mediaId': mid,
        if (count != null && count >= 0) 'count': count,
        'desc': asc,
        'isContinuePlaying': fromCurrent,
        if (fromCurrent) 'oid': aid,
      }
    : const {'viewLater': true};

Future<void> openWatchLaterVideo(
  LaterItemModel item, {
  required Map<String, Object?> arguments,
  CoverTransitionData? coverTransition,
}) async {
  if (item.isPugv ?? false) {
    await PageUtils.viewPugv(seasonId: item.aid);
    return;
  }
  if (item.isPgc ?? false) {
    if (item.bangumi?.epId != null) {
      await PageUtils.viewPgc(epId: item.bangumi!.epId, viewLater: true);
    } else if (item.redirectUrl?.isNotEmpty == true) {
      await PageUtils.pushPgcFromUri(item.redirectUrl!, viewLater: true);
    }
    return;
  }
  final int? cid;
  try {
    cid = item.cid ?? await SearchHttp.ab2c(aid: item.aid, bvid: item.bvid);
  } on Exception catch (error) {
    SmartDialog.showToast(error.toString());
    return;
  }
  if (cid == null) return;
  await PageUtils.toVideoPage(
    bvid: item.bvid,
    aid: item.aid,
    cid: cid,
    cover: item.pic,
    title: item.title,
    dimension: item.dimension,
    coverTransition: coverTransition,
    extraArguments: arguments,
  );
}
