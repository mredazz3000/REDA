import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import '../../app/widgets/buttons.dart';
import '../../app/widgets/reda_card.dart';
import '../../app/widgets/reda_page.dart';
import '../../quran/quran_models.dart' show arabicNumber;
import '../prayer/prayer_time.dart' show formatGregorianShort;
import 'mosque_controller.dart';
import 'mosque_models.dart';
import 'mosque_service.dart';

/// شاشة المساجد القريبة الحقيقية: موقع + بحث في OpenStreetMap + مسافة واتجاه
/// لكل مسجد، وفتح المسجد في تطبيق خرائط.
class MosqueScreen extends StatefulWidget {
  const MosqueScreen({super.key, this.controller});

  /// الاختبارات بتبعت كنترولر جاهز (بخدمة وموقع وهميين).
  final MosqueController? controller;

  @override
  State<MosqueScreen> createState() => _MosqueScreenState();
}

class _MosqueScreenState extends State<MosqueScreen> {
  late final MosqueController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? MosqueController();
    _controller.addListener(_onChanged);
    _controller.start();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onChanged);
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  Future<void> _openMaps(MosqueHit hit) async {
    final bool opened = await _controller.openInMaps(hit);
    if (!mounted) return;
    if (!opened) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('مفيش تطبيق خرائط على الموبايل ده يفتح المكان.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return RedaPage(
      title: 'المساجد القريبة',
      actions: <Widget>[
        IconButton(
          tooltip: 'تحديث',
          onPressed: _controller.busy ? null : _controller.refresh,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: <Widget>[
          ..._statusSection(),
          if (_controller.phase == MosquePhase.ready) ...<Widget>[
            const SizedBox(height: 12),
            for (final MosqueHit hit in _controller.hits)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _MosqueCard(hit: hit, onTap: () => _openMaps(hit)),
              ),
          ],
          const SizedBox(height: 14),
          _footer(),
        ],
      ),
    );
  }

  List<Widget> _statusSection() {
    final MosqueController c = _controller;
    switch (c.phase) {
      case MosquePhase.loading:
        return <Widget>[
          const _InfoCard(
            icon: Icons.travel_explore_rounded,
            text: 'بندوّر على مساجد حواليك على خريطة OpenStreetMap. '
                'طلب الموقع بيحصل وقت فتح الشاشة بس.',
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Center(child: CircularProgressIndicator(color: RedaColors.gold)),
          ),
        ];
      case MosquePhase.permissionDenied:
        return <Widget>[
          _NoticeCard(
            icon: Icons.lock_rounded,
            title: 'صلاحية الموقع مرفوضة',
            text: c.message ?? 'من غير موقع مش بنقدر نلاقي مساجد حواليك.',
            actions: <Widget>[
              GoldButton(label: 'جرّب تاني واسمح بالموقع', onTap: c.retry),
              SoftButton(label: 'افتح إعدادات التطبيق', onTap: c.openAppSettings),
            ],
          ),
        ];
      case MosquePhase.permissionDeniedForever:
        return <Widget>[
          _NoticeCard(
            icon: Icons.lock_rounded,
            title: 'صلاحية الموقع مرفوضة نهائي',
            text: c.message ?? 'لازم تسمح بالموقع من إعدادات التطبيق عشان نلاقي مساجد حواليك.',
            actions: <Widget>[
              GoldButton(label: 'افتح إعدادات التطبيق', onTap: c.openAppSettings),
              SoftButton(label: 'جرّب تاني', onTap: c.retry),
            ],
          ),
        ];
      case MosquePhase.servicesDisabled:
        return <Widget>[
          _NoticeCard(
            icon: Icons.location_off_rounded,
            title: 'خدمات الموقع مقفولة',
            text: c.message ?? 'GPS مقفول من إعدادات الموبايل، فمفيش مكان ندوّر منه.',
            actions: <Widget>[
              GoldButton(label: 'إعدادات الموقع', onTap: c.openLocationSettings),
              SoftButton(label: 'جرّب تاني', onTap: c.retry),
            ],
          ),
        ];
      case MosquePhase.locationUnavailable:
        return <Widget>[
          _NoticeCard(
            icon: Icons.my_location_rounded,
            title: 'مفيش موقع',
            text: c.message ?? 'مقدرناش نحدد موقعك دلوقتي. اتأكد إن GPS شغال وجرّب تاني.',
            actions: <Widget>[
              GoldButton(label: 'جرّب تاني', onTap: c.retry),
              SoftButton(label: 'إعدادات الموقع', onTap: c.openLocationSettings),
            ],
          ),
        ];
      case MosquePhase.offline:
        return <Widget>[
          _NoticeCard(
            icon: Icons.wifi_off_rounded,
            title: 'مفيش اتصال بالإنترنت',
            text: c.problem ?? 'مفيش اتصال بالإنترنت، ومساجد القريبة بتيجي من خريطة على النت.',
            actions: <Widget>[
              GoldButton(label: 'جرّب تاني', onTap: c.retry),
            ],
          ),
        ];
      case MosquePhase.failed:
        return <Widget>[
          _NoticeCard(
            icon: Icons.cloud_off_rounded,
            title: 'خدمة الخرائط مش متاحة',
            text: c.problem ?? 'خدمة الخرائط مردّتش دلوقتي. جرّب تاني بعد شوية.',
            actions: <Widget>[
              GoldButton(label: 'جرّب تاني', onTap: c.retry),
            ],
          ),
        ];
      case MosquePhase.noResults:
        return <Widget>[
          _NoticeCard(
            icon: Icons.location_searching_rounded,
            title: 'مفيش مساجد مسجلة حواليك',
            text: 'مفيش مسجد متسجل على خريطة OpenStreetMap في آخر '
                '${arabicNumber((MosqueService.searchRadiusMeters / 1000).round())} كم من مكانك. '
                'مش معناها إن مفيش مسجد، معناه إن الخريطة مفيهاش سجل هنا.',
            actions: <Widget>[
              GoldButton(label: 'جرّب تاني', onTap: c.retry),
            ],
          ),
          ..._contextCards(),
        ];
      case MosquePhase.ready:
        return <Widget>[
          _InfoCard(
            icon: Icons.place_rounded,
            text: '${arabicNumber(c.hits.length)} مسجد في آخر '
                '${arabicNumber((MosqueService.searchRadiusMeters / 1000).round())} كم، الأقرب الأول.',
          ),
          ..._contextCards(),
        ];
    }
  }

  /// كروت بتوضّح مصدر النتيجة: موقع محفوظ، أو نسخة محفوظة، أو مشكلة اتصال.
  List<Widget> _contextCards() {
    final MosqueController c = _controller;
    final List<Widget> cards = <Widget>[];
    if (c.usingSavedLocation) {
      cards.add(_NoticeCard(
        icon: Icons.history_rounded,
        title: 'النتايج دي حوالين آخر موقع محفوظ',
        text: '${c.message ?? 'مفيش قراءة موقع جديدة دلوقتي.'} '
            'لو انت في مكان تاني، المسافات دي مش بتاعتك.',
        actions: <Widget>[
          GoldButton(label: 'حدّث موقعي', onTap: c.retry),
        ],
      ));
    }
    if (c.fromCache) {
      final DateTime? at = c.cachedAt;
      cards.add(_InfoCard(
        icon: Icons.sd_storage_rounded,
        text: at == null
            ? 'النتايج دي محفوظة على الجهاز من آخر مرة.'
            : 'النتايج دي محفوظة على الجهاز من ${formatGregorianShort(at)}، مش من النت دلوقتي.',
      ));
    }
    if (c.problem != null && c.phase == MosquePhase.ready) {
      cards.add(_InfoCard(icon: Icons.info_outline_rounded, text: c.problem!));
    }
    return cards;
  }

  Widget _footer() {
    final DateTime? dataAt = _controller.dataTimestamp;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          MosqueService.attribution,
          textAlign: TextAlign.center,
          style: const TextStyle(color: RedaColors.muted, fontSize: 11, height: 1.8),
        ),
        if (dataAt != null)
          Text(
            'بيانات الخريطة بتاريخ ${formatGregorianShort(dataAt)}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: RedaColors.muted, fontSize: 11, height: 1.8),
          ),
        const SizedBox(height: 8),
        const Text(
          'بنبعت إحداثياتك لخدمة خرائط OpenStreetMap عشان نلاقي المساجد. '
          'مفيش أي بيانات تانية عنك بتتبعت.',
          textAlign: TextAlign.center,
          style: TextStyle(color: RedaColors.muted, fontSize: 11, height: 1.8),
        ),
      ],
    );
  }
}

class _MosqueCard extends StatelessWidget {
  const _MosqueCard({required this.hit, required this.onTap});

  final MosqueHit hit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return RedaCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: RedaColors.bgDeep.withValues(alpha: 0.5),
              border: Border.all(color: RedaColors.gold.withValues(alpha: 0.35)),
            ),
            child: const Icon(Icons.place_rounded, color: RedaColors.gold, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  hit.mosque.displayName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: hit.mosque.hasName ? RedaColors.ink : RedaColors.muted,
                    fontSize: 14,
                    fontWeight: hit.mosque.hasName ? FontWeight.w700 : FontWeight.w500,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${hit.distanceLabel} · ${hit.directionLabel}',
                  style: const TextStyle(color: RedaColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Transform.rotate(
            angle: hit.bearing * 3.141592653589793 / 180,
            child: const Icon(Icons.navigation_rounded, color: RedaColors.gold, size: 18),
          ),
          const SizedBox(width: 6),
          const Icon(Icons.open_in_new_rounded, color: RedaColors.muted, size: 16),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: RedaCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(icon, color: RedaColors.muted, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(color: RedaColors.muted, fontSize: 12.5, height: 1.8),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({
    required this.icon,
    required this.title,
    required this.text,
    this.actions = const <Widget>[],
  });

  final IconData icon;
  final String title;
  final String text;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: RedaCard(
        borderColor: RedaColors.gold.withValues(alpha: 0.35),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(icon, color: RedaColors.gold, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: RedaColors.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              text,
              style: const TextStyle(color: RedaColors.muted, fontSize: 12.5, height: 1.8),
            ),
            if (actions.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              for (final Widget action in actions)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: action,
                ),
            ],
          ],
        ),
      ),
    );
  }
}
