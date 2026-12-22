import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:reda/features/prayer/city_catalogue.dart';
import 'package:reda/features/prayer/prayer_controller.dart';
import 'package:reda/features/prayer/prayer_location.dart';
import 'package:reda/features/prayer/prayer_service.dart';
import 'package:reda/features/settings/settings_store.dart';
import 'test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('Prayer location and country calculation method', () {
    test('selects country methods and uses MWL for an unmapped country', () {
      expect(calculationMethodForCountry('EG').id, 5);
      expect(calculationMethodForCountry('SA').id, 4);
      expect(calculationMethodForCountry('US').id, 2);
      expect(calculationMethodForCountry('GB').id, 3);
      expect(calculationMethodForCountry('xx').id, 3);
    });

    test('city search matches Arabic, spelling variants, and Latin names', () async {
      final PrayerCityCatalogue catalogue = await PrayerCityCatalogue.load();
      const Map<String, String> expected = <String, String>{
        'القاهرة': '360630',
        'قاهره': '360630',
        'الإسكندرية': '361058',
        'اسكندريه': '361058',
        'أسوان': '359792',
        'Aswan': '359792',
        'المنصورة': '360761',
        'كوم أمبو': '353802',
      };
      for (final MapEntry<String, String> entry in expected.entries) {
        expect(
          catalogue.search(entry.key).any((PrayerCity city) => city.id == entry.value),
          isTrue,
          reason: 'The city search did not find ${entry.key}',
        );
      }
    });

    test('Egypt catalogue includes every governorate capital and major towns', () async {
      final PrayerCityCatalogue catalogue = await PrayerCityCatalogue.load();
      final List<String> egyptianNames = <String>[
        'القاهرة', 'الجيزة', 'الإسكندرية', 'بنها', 'دمنهور', 'شبين الكوم',
        'طنطا', 'كفر الشيخ', 'المنصورة', 'دمياط', 'الزقازيق', 'الإسماعيلية',
        'بورسعيد', 'السويس', 'العريش', 'الطور', 'الغردقة', 'مرسى مطروح',
        'الخارجة', 'أسوان', 'الأقصر', 'قنا', 'سوهاج', 'أسيوط', 'المنيا',
        'بني سويف', 'الفيوم', 'المحلة الكبرى', 'كفر الدوار', 'أخميم',
        'نجع حمادي', 'إدفو', 'جرجا', 'ملوي',
      ];
      for (final String name in egyptianNames) {
        expect(
          catalogue.search(name, limit: 100).any((PrayerCity city) => city.countryCode == 'EG'),
          isTrue,
          reason: 'Missing Egyptian capital or major town: $name',
        );
      }
      expect(catalogue.cities.where((PrayerCity city) => city.countryCode == 'EG').length, greaterThan(200));
      expect(catalogue.cities.length, greaterThan(30000));
    });

    test('city selection survives a SettingsStore restart', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SettingsStore first = await SettingsStore.instance();
      final PrayerLocation london = PrayerLocation.fromCity(
        id: '2643743',
        cityName: 'London',
        countryCode: 'GB',
        countryName: 'United Kingdom',
        latitude: 51.5074,
        longitude: -0.1278,
      );
      await first.setPrayerLocation(london);

      final SettingsStore restored = await SettingsStore.instance();
      expect(restored.prayerLocation.cityName, 'London');
      expect(restored.prayerLocation.latitude, closeTo(51.5074, 0.00001));
      expect(restored.prayerLocation.longitude, closeTo(-0.1278, 0.00001));
      expect(restored.prayerLocation.followsDevice, isFalse);
    });

    test('current-location choice stores the fresh fix and follows the device', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SettingsStore settings = await SettingsStore.instance();
      final PrayerLocation current = PrayerLocation.fromDevice(
        cityId: '2643743',
        cityName: 'London',
        countryCode: 'GB',
        countryName: 'United Kingdom',
        latitude: 51.5074,
        longitude: -0.1278,
      );
      final PrayerController controller = PrayerController(
        settings: settings,
        service: okService(),
        currentLocationResolver: () async => current,
      );

      expect(await controller.selectCurrentLocation(), isTrue);
      final SettingsStore restored = await SettingsStore.instance();
      expect(restored.prayerLocation.followsDevice, isTrue);
      expect(restored.prayerLocation.cityName, 'London');
      expect(restored.prayerLocation.calculationMethodId, 3);
      controller.dispose();
    });

    test('selecting London changes the actual request; a failed London request never returns Cairo', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SettingsStore settings = await SettingsStore.instance();
      final List<Uri> requests = <Uri>[];
      int call = 0;
      final PrayerService service = PrayerService(
        client: MockClient((http.Request request) async {
          requests.add(request.url);
          call++;
          return call == 1 ? http.Response(testResponseBody(), 200) : http.Response('', 500);
        }),
      );
      final PrayerController controller = PrayerController(service: service, settings: settings);
      await controller.load();
      expect(controller.times?.city, PrayerLocation.cairo.displayName);

      final PrayerLocation london = PrayerLocation.fromCity(
        id: '2643743',
        cityName: 'London',
        countryCode: 'GB',
        countryName: 'United Kingdom',
        latitude: 51.5074,
        longitude: -0.1278,
      );
      await controller.selectLocation(london);

      expect(requests, hasLength(2));
      expect(double.parse(requests.last.queryParameters['latitude']!), closeTo(51.5074, 0.00001));
      expect(double.parse(requests.last.queryParameters['longitude']!), closeTo(-0.1278, 0.00001));
      expect(requests.last.queryParameters['method'], '3');
      expect(controller.times, isNull);
      expect(controller.error, contains('500'));
      expect(settings.prayerLocation.cityName, 'London');
      controller.dispose();
    });

    test('same-city network failure uses only that city cache and marks it cached', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SettingsStore settings = await SettingsStore.instance();
      int call = 0;
      final PrayerService service = PrayerService(
        client: MockClient((http.Request request) async {
          call++;
          return call == 1 ? http.Response(testResponseBody(), 200) : http.Response('', 500);
        }),
      );
      final PrayerController controller = PrayerController(service: service, settings: settings);
      await controller.load();
      await controller.refresh();
      expect(controller.times?.city, PrayerLocation.cairo.displayName);
      expect(controller.fromCache, isTrue);
      expect(controller.error, contains('مفيش اتصال'));
      controller.dispose();
    });
  });
}
