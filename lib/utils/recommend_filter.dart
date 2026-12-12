import 'package:PiliPlus/mx/config/config_bus.dart';
import 'package:PiliPlus/mx/feeds/recommendation_rules.dart';
import 'package:PiliPlus/utils/storage_pref.dart';

abstract final class RecommendFilter {
  static final _revision = MxConfigBus.instance.revision(.recommendationRules);
  static int _compiledRevision = -1;
  static late PersonalRecommendationFilter _compiled;

  static PersonalRecommendationFilter get current {
    if (_compiledRevision != _revision.value) {
      _compiled = PersonalRecommendationFilter(
        Pref.recommendationRules,
        app: false,
        now: DateTime.now(),
      );
      _compiledRevision = _revision.value;
    }
    return _compiled;
  }
}
