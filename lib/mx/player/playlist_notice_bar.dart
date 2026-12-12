import 'package:PiliPlus/mx/design/mx_floating_island.dart';
import 'package:PiliPlus/mx/design/mx_notice_entrance.dart';
import 'package:material_ui/material_ui.dart';

class PlaylistNoticeBar extends StatelessWidget {
  const PlaylistNoticeBar({
    super.key,
    required this.title,
    required this.onTap,
  });

  final String title;
  final ValueChanged<BuildContext> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return MxNoticeEntrance(
      child: MxIslandSurface(
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => onTap(context),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 54, maxWidth: 500),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 8),
              child: Row(
                spacing: 12,
                children: [
                  Icon(Icons.playlist_play_rounded, color: colors.onSurface),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall!.copyWith(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.keyboard_arrow_up_rounded,
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
