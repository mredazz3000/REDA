import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import '../../app/widgets/reda_card.dart';
import '../../app/widgets/reda_page.dart';
import 'guide_stage.dart';

/// صفحة «مرشدك رضا»: مكان المرشد، وشرح اللي جاي.
class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return RedaPage(
      title: 'مرشدك رضا',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: <Widget>[
          const GuideStage(),
          const SizedBox(height: 18),
          const Text(
            'رضا هيكون مرشدك جوه التطبيق: يسألك، يفتكر، ويوريك اللي محتاجه في يومك.',
            textAlign: TextAlign.center,
            style: TextStyle(color: RedaColors.muted, fontSize: 14, height: 1.9),
          ),
          const SizedBox(height: 20),
          RedaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'اللي بيتجهّز',
                  style: TextStyle(
                    color: RedaColors.ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                ...<String>[
                  'شخصية ثلاثية الأبعاد متحركة، مستوحاة من صورة والده.',
                  'تعبيرات وحركات بتتغير حسب الوقت والمناسبة.',
                  'صوت وحديث تفاعلي بدون أي خدمة مدفوعة.',
                  'زر سريع في الرئيسية يفتح المرشد في أي وقت.',
                  'إمكانية إخفاء المرشد من الإعدادات.',
                ].map(
                  (String line) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Padding(
                          padding: EdgeInsets.only(top: 3),
                          child: Icon(Icons.check_rounded, size: 16, color: RedaColors.gold),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            line,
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
          const SizedBox(height: 16),
          const Text(
            'الشخصية لسه مش موجودة. المكان في الواجهة والبنية البرمجية جاهزين، '
            'وبس النموذج المعتمد اللي بيتحط هنا.',
            textAlign: TextAlign.center,
            style: TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.8),
          ),
        ],
      ),
    );
  }
}
