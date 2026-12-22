import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import '../../app/widgets/feature_state.dart';

/// المكان المحجوز لشخصية «مرشدك رضا» ثلاثية الأبعاد.
///
/// البنية جاهزة للنموذج الجاي: لما يبقى فيه موديل معتمد، بيتحط في [child]
/// من غير أي تغيير في تصميم الشاشة. لغاية ساعتها بيعرض بطاقة تعريفية أنيقة،
/// ومش بيدّعي إن الشخصية موجودة.
class GuideStage extends StatelessWidget {
  const GuideStage({super.key, this.child, this.height = 240});

  /// هنا هيتحط موديل 3D أو أي مشهد متحرك للمرشد لاحقًا.
  final Widget? child;

  final double height;

  @override
  Widget build(BuildContext context) {
    final Widget? model = child;
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF0F3B2E), Color(0xFF08251C)],
        ),
        border: Border.all(color: RedaColors.gold.withValues(alpha: 0.35)),
      ),
      clipBehavior: Clip.antiAlias,
      child: model ??
          Stack(
            children: <Widget>[
              Positioned.fill(child: CustomPaint(painter: _StageArchPainter())),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 74,
                      height: 74,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: RedaColors.bgDeep.withValues(alpha: 0.55),
                        border: Border.all(
                          color: RedaColors.gold.withValues(alpha: 0.55),
                        ),
                      ),
                      child: const Icon(
                        Icons.view_in_ar_rounded,
                        size: 34,
                        color: RedaColors.gold,
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'مرشدك رضا',
                      style: TextStyle(
                        color: RedaColors.ink,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'المكان ده محجوز للمرشد',
                      style: TextStyle(color: RedaColors.muted, fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    const StateChip(state: FeatureState.comingSoon),
                  ],
                ),
              ),
            ],
          ),
    );
  }
}

/// قوس ذهبي خفيف في الخلفية، مبني من خطوط بس، بدون أي صورة شخص.
class _StageArchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = RedaColors.gold.withValues(alpha: 0.18);

    final double w = size.width;
    final double h = size.height;
    for (int i = 0; i < 3; i++) {
      final double inset = 18.0 + i * 16;
      final Path arch = Path()
        ..moveTo(inset, h)
        ..lineTo(inset, h * 0.45)
        ..quadraticBezierTo(w / 2, h * 0.02 + inset, w - inset, h * 0.45)
        ..lineTo(w - inset, h);
      canvas.drawPath(arch, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
