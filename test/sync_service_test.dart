/// اختبارات خدمة المزامنة: المزامنة إضافة، وفشلها مش بيرمي استثناء على
/// التطبيق ولا بيمنع القراءة.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:reda/account/account_service.dart';
import 'package:reda/sync/local_sync_store.dart';
import 'package:reda/sync/sync_repository.dart';
import 'package:reda/sync/sync_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAccount implements AccountService {
  _FakeAccount({this.user});

  AccountUser? user;

  @override
  AccountUser? get current => user;

  @override
  Stream<AccountUser?> get changes => const Stream<AccountUser?>.empty();

  @override
  Future<AccountUser> ensureAnonymous() async =>
      user ??= const AccountUser(uid: 'uid-a', kind: AccountKind.anonymous);

  @override
  bool get googleSignInAvailable => false;

  @override
  Future<AccountLinkOutcome> signInWithGoogle() async => AccountLinkOutcome.signedIn;

  @override
  Future<void> signOut() async => user = null;
}

class _FakeRepository implements SyncRepository {
  _FakeRepository({this.error});

  final Object? error;
  final Map<String, Map<String, dynamic>> docs = <String, Map<String, dynamic>>{};
  int pushes = 0;

  @override
  Future<Map<String, dynamic>?> pull({required String uid, required String docId}) async {
    if (error != null) throw error!;
    return docs[docId];
  }

  @override
  Future<void> push({
    required String uid,
    required String docId,
    required Map<String, dynamic> data,
  }) async {
    if (error != null) throw error!;
    pushes++;
    docs[docId] = data;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('من غير حساب: الحالة signedOut ومفيش أي كتابة', () async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final _FakeRepository repo = _FakeRepository();
    final SyncService sync = SyncService(
      repository: repo,
      account: _FakeAccount(),
      local: LocalSyncStore(prefs),
    );
    expect(await sync.syncNow(), SyncStatus.signedOut);
    expect(repo.pushes, 0);
  });

  test('مفيش نت: بترجع offline ومش بترمي استثناء', () async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('quran.bookmarks', <String>['2:255']);
    final SyncService sync = SyncService(
      repository: _FakeRepository(error: const SyncUnavailable('unavailable')),
      account: _FakeAccount(user: const AccountUser(uid: 'uid-a', kind: AccountKind.google)),
      local: LocalSyncStore(prefs),
    );
    expect(await sync.syncNow(), SyncStatus.offline);
    // البيانات المحلية فضلت زي ما هي.
    expect(prefs.getStringList('quran.bookmarks'), <String>['2:255']);
  });

  test('خطأ غريب: failed ومش بترمي استثناء', () async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final SyncService sync = SyncService(
      repository: _FakeRepository(error: StateError('boom')),
      account: _FakeAccount(user: const AccountUser(uid: 'uid-a', kind: AccountKind.google)),
      local: LocalSyncStore(prefs),
    );
    expect(await sync.syncNow(), SyncStatus.failed);
  });

  test('أول مزامنة بترفع المحلي، وتاني مزامنة بتدمج الأحدث', () async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('quran.bookmarks', <String>['2:255']);
    await prefs.setString('quran.lastRead', '2:255');
    await prefs.setInt('sync.quran.lastReadAt', 100);
    final _FakeRepository repo = _FakeRepository();
    final SyncService sync = SyncService(
      repository: repo,
      account: _FakeAccount(user: const AccountUser(uid: 'uid-a', kind: AccountKind.google)),
      local: LocalSyncStore(prefs),
    );
    expect(await sync.syncNow(), SyncStatus.ok);
    expect(repo.docs.containsKey('quran'), isTrue);

    // جهاز تاني قرأ أبعد بعدين.
    repo.docs['quran'] = <String, dynamic>{
      'bookmarks': <String, bool>{'2:255': true, '18:10': true},
      'stamps': <String, int>{'2:255': 100, '18:10': 200},
      'lastRead': '18:10',
      'lastReadAt': 200,
    };
    expect(await sync.syncNow(), SyncStatus.ok);
    expect(prefs.getString('quran.lastRead'), '18:10');
    expect(prefs.getStringList('quran.bookmarks'), containsAll(<String>['2:255', '18:10']));
  });

  test('حالة المزامنة بتوصل للواجهة عبر تغيير الإشعارات', () async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final SyncService sync = SyncService(
      repository: _FakeRepository(),
      account: _FakeAccount(user: const AccountUser(uid: 'uid-a', kind: AccountKind.google)),
      local: LocalSyncStore(prefs),
    );
    int notifications = 0;
    sync.addListener(() => notifications++);
    await sync.syncNow();
    expect(notifications, greaterThan(0));
    expect(sync.status, SyncStatus.ok);
  });
}
