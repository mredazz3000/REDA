/// اختيار خادم Overpass الإقليمي المناسب لإحداثيات المستخدم.
///
/// الخادم الأساسي اللي بنستخدمه (ovp.dresel.systems) بيقدّم بيانات كل قارة
/// على حدة، مش بيانات العالم كله في خادم واحد. الاختيار هنا تقريبي: لو غلط،
/// البحث بيرجع فاضي، وساعتها الكود بيجرّب الخادم العالمي قبل ما يقول
/// «مفيش مساجد». يعني الغلط بيكلّف طلب زيادة، مش نتيجة غلط.
String overpassRegion({required double latitude, required double longitude}) {
  // أفريقيا: القارة ومعظم مصر، وسيناء لغاية ٣٤٫٦ شرق. القرن الأفريقي لوحده
  // لأن خط طوله بيعدّي ٣٤٫٦.
  final bool africa = (latitude >= -36 &&
          latitude <= 37.5 &&
          longitude >= -20 &&
          longitude <= 34.6) ||
      (latitude >= -36 && latitude <= 12.5 && longitude > 34.6 && longitude <= 52);
  if (africa) return 'af';

  // أوروبا: بتشمل تركيا وقبرص في قسم Geofabrik.
  if (latitude >= 34 && latitude <= 72 && longitude >= -25 && longitude <= 45) return 'eu';

  // آسيا: الشرق الأوسط وآسيا كلها، من تركيا لليابان وإندونيسيا.
  if (latitude >= -11 && latitude <= 82 && longitude >= 26 && longitude <= 180) return 'as';

  if (latitude >= 7 && latitude <= 84 && longitude >= -170 && longitude <= -50) return 'na';
  if (latitude >= -56 && latitude <= 13 && longitude >= -82 && longitude <= -34) return 'sa';
  if (latitude >= -48 && latitude <= -10 && longitude >= 110 && longitude <= 180) return 'oc';

  // مش عارفين القارة: نجرّب أوروبا، ولو رجعت فاضية الكود بيجرّب العالمي.
  return 'eu';
}
