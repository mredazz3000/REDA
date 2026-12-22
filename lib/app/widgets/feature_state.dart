import 'package:material_ui/material_ui.dart';

import '../theme/reda_theme.dart';

/// الحالات الثلاث الإلزامية لأي ميزة في REDA (قسم ٦ في المواصفات).
enum FeatureState {
  /// ميزة منفذة ومختبرة: الزر بيشتغل وبيدي نتيجة حقيقية.
  ready,

  /// ميزة تحت التطوير: بتظهر بعلامة «قريبًا» وبشرح واضح، من غير أي عملية وهمية.
  comingSoon,

  /// ميزة محتاجة صلاحية (إنترنت / موقع / إشعارات) ولسه مش مفعّلة.
  needsPermission,
}

extension FeatureStateInfo on FeatureState {
  String get label {
    switch (this) {
      case FeatureState.ready:
        return 'متاح';
      case FeatureState.comingSoon:
        return 'قريبًا';
      case FeatureState.needsPermission:
        return 'يحتاج صلاحية';
    }
  }

  Color get color {
    switch (this) {
      case FeatureState.ready:
        return RedaColors.success;
      case FeatureState.comingSoon:
        return RedaColors.gold;
      case FeatureState.needsPermission:
        return RedaColors.goldDeep;
    }
  }

  IconData get icon {
    switch (this) {
      case FeatureState.ready:
        return Icons.check_circle_rounded;
      case FeatureState.comingSoon:
        return Icons.schedule_rounded;
      case FeatureState.needsPermission:
        return Icons.lock_rounded;
    }
  }
}

/// شارة صغيرة توضّح حالة الميزة.
class StateChip extends StatelessWidget {
  const StateChip({super.key, required this.state, this.compact = false});

  final FeatureState state;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 7 : 10, vertical: compact ? 2 : 5),
      decoration: BoxDecoration(
        color: state.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: state.color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(state.icon, size: compact ? 9 : 12, color: state.color),
          SizedBox(width: compact ? 3 : 5),
          Flexible(
            child: Text(
              state.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: state.color,
                fontSize: compact ? 9 : 11,
                fontWeight: FontWeight.w600,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
