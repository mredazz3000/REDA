import 'package:material_ui/material_ui.dart';

import '../theme/reda_theme.dart';
import 'feature_state.dart';
import 'reda_card.dart';
import 'reda_page.dart';

/// شاشة تعريفية لميزة لسه مش جاهزة.
///
/// بتستخدم للحالتين: «قريبًا» و«يحتاج صلاحية». مفيش فيها أي زر بيدّعي إنه
/// بينفّذ حاجة: كل اللي فيها شرح واضح، وزرار رجوع بس.
class FeatureInfoScreen extends StatelessWidget {
  const FeatureInfoScreen({
    super.key,
    required this.title,
    required this.icon,
    required this.state,
    required this.summary,
    this.points = const <String>[],
    this.pointsTitle,
    this.footnote,
  }) : assert(state != FeatureState.ready, 'الشاشة دي للحالات غير المكتملة بس');

  final String title;
  final IconData icon;
  final FeatureState state;
  final String summary;
  final List<String> points;
  final String? pointsTitle;
  final String? footnote;

  @override
  Widget build(BuildContext context) {
    return RedaPage(
      title: title,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: <Widget>[
          Center(
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: RedaColors.greenDeep.withValues(alpha: 0.35),
                border: Border.all(color: RedaColors.gold.withValues(alpha: 0.45), width: 1.4),
              ),
              child: Icon(icon, size: 42, color: RedaColors.gold),
            ),
          ),
          const SizedBox(height: 18),
          Center(child: StateChip(state: state)),
          const SizedBox(height: 16),
          Text(
            summary,
            textAlign: TextAlign.center,
            style: const TextStyle(color: RedaColors.muted, fontSize: 14, height: 1.9),
          ),
          if (points.isNotEmpty) ...<Widget>[
            const SizedBox(height: 24),
            RedaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (pointsTitle != null) ...<Widget>[
                    Text(
                      pointsTitle!,
                      style: const TextStyle(
                        color: RedaColors.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  ...points.map(
                    (String point) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Padding(
                            padding: EdgeInsets.only(top: 3),
                            child: Icon(
                              Icons.check_rounded,
                              size: 16,
                              color: RedaColors.gold,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              point,
                              style: const TextStyle(
                                color: RedaColors.ink,
                                fontSize: 13,
                                height: 1.8,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (footnote != null) ...<Widget>[
            const SizedBox(height: 18),
            Text(
              footnote!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.8),
            ),
          ],
        ],
      ),
    );
  }
}
