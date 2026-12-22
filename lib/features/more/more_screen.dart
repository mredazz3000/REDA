import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import '../../app/widgets/feature_info_screen.dart';
import '../../app/widgets/feature_state.dart';
import '../../app/widgets/feature_tile.dart';
import '../../app/widgets/reda_card.dart';
import '../../app/widgets/reda_page.dart';
import '../guide/guide_screen.dart';
import '../prayer/prayer_controller.dart';
import '../prayer/prayer_times_screen.dart';
import '../settings/settings_screen.dart';
import '../settings/settings_store.dart';
import '../tasbih/tasbih_screen.dart';

/// «المزيد»: كل الأدوات الإسلامية والإعدادات في مكان واحد.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key, required this.prayers, required this.settings});

  final PrayerController prayers;
  final SettingsStore settings;

  @override
  Widget build(BuildContext context) {
    final List<_ToolSpec> tools = <_ToolSpec>[
      _ToolSpec(
        icon: Icons.schedule_rounded,
        label: 'أوقات الصلاة',
        state: FeatureState.ready,
        open: () => PrayerTimesScreen(prayers: prayers),
      ),
      _ToolSpec(
        icon: Icons.calendar_month_rounded,
        label: 'التقويم الهجري',
        state: FeatureState.comingSoon,
        open: () => const FeatureInfoScreen(
          title: 'التقويم الهجري',
          icon: Icons.calendar_month_rounded,
          state: FeatureState.comingSoon,
          summary: 'التاريخ الهجري النهارده ظاهر في الرئيسية. التقويم الشهري الكامل '
              'بيتجهّز، ومحتاج طريقة حساب موثوقة عشان يطابق التواريخ المحلية.',
          points: <String>[
            'شهر هجري كامل بأيامه، وتنقّل بين الشهور.',
            'تحويل بين التاريخ الهجري والميلادي.',
            'مناسبات وأيام مهمة في الشهر.',
          ],
          footnote: 'التاريخ اللي في الرئيسية جاي من نفس مصدر المواقيت، ومتحقق منه.',
        ),
      ),
      _ToolSpec(
        icon: Icons.checklist_rounded,
        label: 'متابعة الصلاة والصيام',
        state: FeatureState.comingSoon,
        open: () => const FeatureInfoScreen(
          title: 'متابعة الصلاة والصيام',
          icon: Icons.checklist_rounded,
          state: FeatureState.comingSoon,
          summary: 'سجل بسيط لصلواتك وصيامك، محفوظ على جهازك بس ومحدش بيشوفه غيرك.',
          points: <String>[
            'تعليم الصلوات الخمس كل يوم.',
            'تسجيل أيام الصيام والتطوّع.',
            'إحصائية أسبوعية وشهرية.',
            'كله على الجهاز، بدون حساب وبدون رفع لأي سيرفر.',
          ],
          footnote: 'الشاشة دي مش بتسجّل أي حاجة دلوقتي، عشان مش عايزين نسجّل بيانات '
              'على إنها محفوظة وهي مش محفوظة.',
        ),
      ),
      _ToolSpec(
        icon: Icons.explore_rounded,
        label: 'اتجاه القبلة',
        state: FeatureState.needsPermission,
        open: () => const FeatureInfoScreen(
          title: 'اتجاه القبلة',
          icon: Icons.explore_rounded,
          state: FeatureState.needsPermission,
          summary: 'القبلة محتاجة صلاحية الموقع وحسّاس البوصلة في الموبايل. '
              'الصلاحية هتتطلب وقت ما الميزة تتفتح فعلاً، مش دلوقتي.',
          pointsTitle: 'ليه محتاجين الصلاحية',
          points: <String>[
            'الموقع عشان نحسب اتجاه الكعبة من مكانك بالظبط.',
            'البوصلة عشان السهم يلف مع حركة الموبايل.',
            'لو رفضت الصلاحية، التطبيق هيشتغل عادي وبس الميزة دي مش هتتاح.',
          ],
          footnote: 'مفيش أي طلب صلاحية بيحصل من الشاشة دي، ومفيش سهم بيتحرك.',
        ),
      ),
      _ToolSpec(
        icon: Icons.location_on_rounded,
        label: 'المساجد القريبة',
        state: FeatureState.needsPermission,
        open: () => const FeatureInfoScreen(
          title: 'المساجد القريبة',
          icon: Icons.location_on_rounded,
          state: FeatureState.needsPermission,
          summary: 'المساجد القريبة محتاجة الموقع والإنترنت عشان تدوّر على مساجد حقيقية '
              'حواليك. من غيرهم مفيش نتايج، ومش هنعرض مساجد من عندنا.',
          pointsTitle: 'إيه اللي هيتطلب',
          points: <String>[
            'صلاحية الموقع، وتتطلب وقت فتح الميزة.',
            'اتصال بالإنترنت، ورسالة واضحة لو مفيش نت.',
            'مسافات واتجاهات لمساجد موجودة فعلاً.',
          ],
          footnote: 'مفيش نتايج مساجد على الشاشة دي، عشان مفيش بيانات حقيقية لسه.',
        ),
      ),
      _ToolSpec(
        icon: Icons.fingerprint_rounded,
        label: 'السبحة الإلكترونية',
        state: FeatureState.ready,
        open: () => const TasbihScreen(),
      ),
      _ToolSpec(
        icon: Icons.image_rounded,
        label: 'الخلفيات الإسلامية',
        state: FeatureState.comingSoon,
        open: () => const FeatureInfoScreen(
          title: 'الخلفيات الإسلامية',
          icon: Icons.image_rounded,
          state: FeatureState.comingSoon,
          summary: 'خلفيات أنيقة بهوية REDA، تختار منها وتحطها على الرئيسية.',
          points: <String>[
            'مجموعة خلفيات مرسومة بهوية التطبيق.',
            'معاينة قبل الحفظ.',
            'حجم صغير عشان التطبيق يفضل خفيف.',
          ],
        ),
      ),
      _ToolSpec(
        icon: Icons.card_giftcard_rounded,
        label: 'كروت التهنئة',
        state: FeatureState.comingSoon,
        open: () => const FeatureInfoScreen(
          title: 'كروت التهنئة',
          icon: Icons.card_giftcard_rounded,
          state: FeatureState.comingSoon,
          summary: 'كروت جاهزة للمناسبات: رمضان، العيد، الجمعة، والنجاح.',
          points: <String>[
            'تصميمات عربية بهوية REDA.',
            'تخصيص الاسم والرسالة.',
            'مشاركة الكارت كصورة.',
          ],
        ),
      ),
      _ToolSpec(
        icon: Icons.volunteer_activism_rounded,
        label: 'الأدعية',
        state: FeatureState.comingSoon,
        open: () => const FeatureInfoScreen(
          title: 'الأدعية',
          icon: Icons.volunteer_activism_rounded,
          state: FeatureState.comingSoon,
          summary: 'أدعية مأثورة مرتبة حسب الحاجة: الهم، الرزق، الشفاء، والسفر.',
          points: <String>[
            'أدعية من القرآن والسنة بس.',
            'تصنيف حسب الموقف.',
            'نسخ الدعاء ومشاركته.',
          ],
          footnote: 'مش بنكتب أدعية من عندنا. النصوص هتتنقل من مصادرها بالكامل.',
        ),
      ),
      _ToolSpec(
        icon: Icons.library_books_rounded,
        label: 'المكتبة الإسلامية',
        state: FeatureState.comingSoon,
        open: () => const FeatureInfoScreen(
          title: 'المكتبة الإسلامية',
          icon: Icons.library_books_rounded,
          state: FeatureState.comingSoon,
          summary: 'كتب ومراجع إسلامية أساسية للقراءة بدون إنترنت.',
          points: <String>[
            'كتب مختارة بحجم معقول للموبايل.',
            'بحث جوه الكتاب.',
            'قراءة بدون إنترنت زي القرآن.',
          ],
        ),
      ),
      _ToolSpec(
        icon: Icons.nights_stay_rounded,
        label: 'رمضان',
        state: FeatureState.comingSoon,
        open: () => const FeatureInfoScreen(
          title: 'رمضان',
          icon: Icons.nights_stay_rounded,
          state: FeatureState.comingSoon,
          summary: 'قسم خاص برمضان: عدّاد الأيام، خطة ختمة، وأذكار الشهر.',
          points: <String>[
            'عدّاد الأيام المتبقية على رمضان.',
            'خطة ختمة القرآن في الشهر.',
            'أدعية وأذكار رمضان.',
          ],
          footnote: 'العدّاد محتاج تقويم هجري موثوق، وهو نفس اللي بيتجهّز في قسم التقويم.',
        ),
      ),
      _ToolSpec(
        icon: Icons.alarm_rounded,
        label: 'منبه الفجر',
        state: FeatureState.needsPermission,
        open: () => const FeatureInfoScreen(
          title: 'منبه الفجر',
          icon: Icons.alarm_rounded,
          state: FeatureState.needsPermission,
          summary: 'منبه مضبوط على وقت الفجر بتاعك. محتاج صلاحية الإشعارات عشان يفضل '
              'شغال حتى لو التطبيق مقفول.',
          pointsTitle: 'إيه اللي هيتطلب',
          points: <String>[
            'صلاحية الإشعارات، وتتطلب وقت تفعيل المنبه.',
            'إذن تشغيل في الخلفية على أندرويد.',
            'لو الصلاحية اترفضت، بنقولك بصراحة إن المنبه مش هيشتغل.',
          ],
          footnote: 'مفيش منبه متضبوط دلوقتي، ومفيش صلاحيات اتطلبت.',
        ),
      ),
      _ToolSpec(
        icon: Icons.settings_rounded,
        label: 'الإعدادات',
        state: FeatureState.ready,
        open: () => SettingsScreen(settings: settings),
      ),
    ];

    return RedaPage(
      title: 'الأدوات والإعدادات',
      subtitle: 'كل حاجة في مكان واحد',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: <Widget>[
          RedaCard(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const GuideScreen()),
            ),
            borderColor: RedaColors.gold.withValues(alpha: 0.38),
            child: Row(
              children: <Widget>[
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: RedaColors.bgDeep.withValues(alpha: 0.5),
                    border: Border.all(color: RedaColors.gold.withValues(alpha: 0.35)),
                  ),
                  child: const Icon(Icons.view_in_ar_rounded, color: RedaColors.gold, size: 24),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'مرشدك رضا',
                        style: TextStyle(
                          color: RedaColors.ink,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 6),
                      StateChip(state: FeatureState.comingSoon),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_left_rounded, color: RedaColors.muted),
              ],
            ),
          ),
          const SizedBox(height: 18),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.74,
            ),
            itemCount: tools.length,
            itemBuilder: (BuildContext context, int index) {
              final _ToolSpec tool = tools[index];
              return FeatureTile(
                icon: tool.icon,
                label: tool.label,
                state: tool.state,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => tool.open()),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ToolSpec {
  const _ToolSpec({
    required this.icon,
    required this.label,
    required this.state,
    required this.open,
  });

  final IconData icon;
  final String label;
  final FeatureState state;
  final Widget Function() open;
}
