import 'package:material_ui/material_ui.dart';

import '../theme/reda_theme.dart';
import 'feature_state.dart';
import 'reda_card.dart';

/// مربع أداة في شبكة «الأدوات والإعدادات».
class FeatureTile extends StatelessWidget {
  const FeatureTile({
    super.key,
    required this.icon,
    required this.label,
    required this.state,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final FeatureState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool ready = state == FeatureState.ready;
    return RedaCard(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
      radius: 18,
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: RedaColors.greenDeep.withValues(alpha: ready ? 0.55 : 0.30),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: RedaColors.gold.withValues(alpha: ready ? 0.35 : 0.16),
              ),
            ),
            child: Icon(
              icon,
              size: 22,
              color: ready ? RedaColors.gold : RedaColors.goldDeep,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: ready ? RedaColors.ink : RedaColors.muted,
              fontSize: 11,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (!ready) ...<Widget>[
            const SizedBox(height: 4),
            StateChip(state: state, compact: true),
          ],
        ],
      ),
    );
  }
}
