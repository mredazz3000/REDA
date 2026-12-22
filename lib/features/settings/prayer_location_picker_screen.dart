import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import '../../app/widgets/reda_card.dart';
import '../../app/widgets/reda_page.dart';
import '../prayer/city_catalogue.dart';
import '../prayer/prayer_controller.dart';
import '../settings/settings_store.dart';

class PrayerLocationPickerScreen extends StatefulWidget {
  const PrayerLocationPickerScreen({
    super.key,
    required this.settings,
    required this.prayers,
  });

  final SettingsStore settings;
  final PrayerController prayers;

  @override
  State<PrayerLocationPickerScreen> createState() => _PrayerLocationPickerScreenState();
}

class _PrayerLocationPickerScreenState extends State<PrayerLocationPickerScreen> {
  late final Future<PrayerCityCatalogue> _catalogue = PrayerCityCatalogue.load();
  String _query = '';
  bool _locating = false;

  Future<void> _chooseCity(PrayerCity city) async {
    await widget.prayers.selectLocation(city.toLocation());
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _chooseCurrentLocation() async {
    setState(() => _locating = true);
    final bool selected = await widget.prayers.selectCurrentLocation();
    if (!mounted) return;
    setState(() => _locating = false);
    if (selected) {
      Navigator.of(context).pop();
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(widget.prayers.error ?? 'مقدرناش نحدد موقعك الحالي.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RedaPage(
      title: 'اختيار المدينة',
      subtitle: 'اختار مدينة أو استخدم موقعك الحالي',
      child: FutureBuilder<PrayerCityCatalogue>(
        future: _catalogue,
        builder: (BuildContext context, AsyncSnapshot<PrayerCityCatalogue> snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text(
                'قائمة المدن مش متاحة دلوقتي. جرّب تقفل الشاشة وتفتحها تاني.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: RedaColors.muted, height: 1.7),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator(color: RedaColors.gold));
          }
          final PrayerCityCatalogue catalogue = snapshot.data!;
          final List<PrayerCity> results = catalogue.search(_query, limit: 100);
          final String selectedKey = widget.settings.prayerLocation.selectionKey;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: <Widget>[
              RedaCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'الموقع الحالي',
                      style: const TextStyle(
                        color: RedaColors.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.settings.prayerLocation.displayName,
                      style: const TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.6),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _locating ? null : _chooseCurrentLocation,
                        icon: _locating
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.my_location_rounded),
                        label: Text(_locating ? 'بنحدد موقعك...' : 'استخدم موقعي الحالي'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                textDirection: TextDirection.rtl,
                onChanged: (String value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: 'ابحث بالعربي أو بالإنجليزي',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'مسح البحث',
                          onPressed: () => setState(() => _query = ''),
                          icon: const Icon(Icons.close_rounded),
                        ),
                ),
              ),
              const SizedBox(height: 12),
              if (results.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(22),
                  child: Text(
                    'مفيش مدن مطابقة. جرّب كتابة الاسم بطريقة تانية أو استخدم موقعك الحالي.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: RedaColors.muted, height: 1.7),
                  ),
                )
              else
                ...results.map((PrayerCity city) {
                  final bool selected = selectedKey == 'city:${city.id}';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: RedaCard(
                      onTap: () => _chooseCity(city),
                      borderColor: selected
                          ? RedaColors.gold.withValues(alpha: 0.55)
                          : RedaColors.gold.withValues(alpha: 0.12),
                      child: Row(
                        children: <Widget>[
                          const Icon(Icons.location_city_rounded, color: RedaColors.gold, size: 21),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  city.localizedName,
                                  style: const TextStyle(
                                    color: RedaColors.ink,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  city.localizedCountry,
                                  style: const TextStyle(color: RedaColors.muted, fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                          if (selected)
                            const Icon(Icons.check_circle_rounded, color: RedaColors.gold, size: 20),
                        ],
                      ),
                    ),
                  );
                }),
              const SizedBox(height: 8),
              const Text(
                'قائمة المدن من GeoNames. عند اختيار المدينة تُحسب المواقيت من إحداثياتها.',
                textAlign: TextAlign.center,
                style: TextStyle(color: RedaColors.muted, fontSize: 11, height: 1.6),
              ),
            ],
          );
        },
      ),
    );
  }
}
