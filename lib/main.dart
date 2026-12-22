import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:material_ui/material_ui.dart';

import 'account/account_runtime.dart';
import 'account/account_service.dart';
import 'account/firebase_account_service.dart';
import 'app/theme/reda_theme.dart';
import 'features/adhan/adhan_controller.dart';
import 'features/prayer/prayer_controller.dart';
import 'features/prayer/prayer_models.dart';
import 'features/prayer/prayer_service.dart';
import 'features/settings/settings_store.dart';
import 'features/shell/root_shell.dart';
import 'firebase_options.dart';
import 'quran/quran_audio_service.dart';
import 'sync/firestore_sync_repository.dart';
import 'sync/local_sync_store.dart';
import 'sync/sync_service.dart';

// التطبيق بيستخدم أدوات المواقيت والتواريخ من مكان واحد، والاختبارات بتستوردها من هنا.
export 'features/prayer/prayer_models.dart';
export 'features/prayer/prayer_service.dart' show PrayerException, PrayerService, friendlyPrayerError;
export 'features/prayer/prayer_time.dart';

/// هل Firebase اتظبط على الجهاز ده؟
///
/// لو الإعداد فشل لأي سبب، التطبيق بيكمّل عادي: كل حاجة تانية شغالة أوفلاين،
/// والحلقات بس هي اللي بتقول «مفيش اتصال» بدل ما تدّعي إنها شغالة.
bool firebaseReady = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // خدمة الصوت: التلاوة بتفضل شغالة والشاشة مقفولة.
  await initQuranAudioService();
  await setupFirebase();
  final SettingsStore settings = await SettingsStore.instance();
  runApp(RedaApp(settings: settings));
  // الحساب والمزامنة بعد أول إطار، ومش بيتستنوا: التطبيق بيفتح ويقرا
  // عادي حتى لو Firebase أو النت مش موجودين.
  unawaited(_startAccountAndSync());
}

/// بيجهّز الحساب والمزامنة في الخلفية. أي فشل هنا بيتسجل وخلاص.
Future<void> _startAccountAndSync() async {
  if (!firebaseReady) return;
  try {
    final FirebaseAccountService account = FirebaseAccountService();
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final SyncService sync = SyncService(
      repository: FirestoreSyncRepository(),
      account: account,
      local: LocalSyncStore(prefs),
    );
    AccountRuntime.install(AccountRuntime(account: account, sync: sync));
    // المزامنة بتبدأ لما يكون فيه حساب Google. المستخدم المجهول بيشتغل
    // زي ما هو، وكل حاجة عنده على الجهاز.
    if (account.current?.kind == AccountKind.google) {
      await sync.syncNow();
    }
  } catch (_) {
    // المزامنة إضافة: فشلها مش بيأثر على التطبيق.
  }
}

/// بيهيّئ Firebase مرة واحدة، وبيرجع نجح ولا لأ من غير ما يوقف التطبيق.
Future<bool> setupFirebase() async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    }
    firebaseReady = true;
  } catch (_) {
    firebaseReady = false;
  }
  return firebaseReady;
}

/// تطبيق REDA | رضا.
class RedaApp extends StatefulWidget {
  const RedaApp({super.key, this.settings, this.prayerService});

  /// الإعدادات المحفوظة. لو مش متبعتة، التطبيق بيحمّلها بنفسه.
  final SettingsStore? settings;

  /// مصدر المواقيت. الاختبارات بتبعت واحد وهمي عشان تجرّب حالات الخطأ.
  final PrayerService? prayerService;

  @override
  State<RedaApp> createState() => _RedaAppState();
}

class _RedaAppState extends State<RedaApp> {
  late final PrayerController _prayers = PrayerController(service: widget.prayerService);
  SettingsStore? _settings;
  PrayerTimes? _adhanSyncedTimes;

  @override
  void initState() {
    super.initState();
    _settings = widget.settings;
    // الأذان بيتسجّل من جديد كل مرة المواقيت بتتغيّر، حتى لو المستخدم مش فاتح
    // شاشة الأذان. لو الأذان مقفول، النداء ده مش بيعمل حاجة.
    _prayers.addListener(_syncAdhan);
    final SettingsStore? initialSettings = _settings;
    if (initialSettings != null) {
      _prayers.attachSettings(initialSettings);
      _prayers.load();
    } else {
      SettingsStore.instance().then((SettingsStore store) {
        if (!mounted) return;
        _prayers.attachSettings(store);
        _settings = store;
        _prayers.load();
        setState(() {});
      });
    }
  }

  void _syncAdhan() {
    final SettingsStore? settings = _settings;
    final PrayerTimes? times = _prayers.times;
    if (settings == null || times == null || identical(times, _adhanSyncedTimes)) {
      return;
    }
    _adhanSyncedTimes = times;
    unawaited(AdhanRuntime.sync(settings: settings, prayers: _prayers));
  }

  @override
  void dispose() {
    _prayers.removeListener(_syncAdhan);
    _prayers.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final SettingsStore? settings = _settings;
    return MaterialApp(
      title: 'REDA',
      debugShowCheckedModeBanner: false,
      theme: buildRedaTheme(),
      locale: const Locale('ar'),
      supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (BuildContext context, Widget? child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: settings == null
          ? const _Splash()
          : RootShell(prayers: _prayers, settings: settings),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: RedaColors.bg,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'رضا',
              style: TextStyle(
                color: RedaColors.gold,
                fontSize: 34,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'REDA',
              style: TextStyle(
                color: RedaColors.muted,
                fontSize: 11,
                letterSpacing: 5,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: 26),
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2, color: RedaColors.gold),
            ),
          ],
        ),
      ),
    );
  }
}
