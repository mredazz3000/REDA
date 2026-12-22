/// المزامنة نفسها: بتقرا المحلي، بتقرا السيرفر، بتدمج بقواعد
/// [sync_models.dart]، وبتكتب الناتج في المكانين.
///
/// المزامنة إضافة: أي فشل فيها بيرجع حالة، ومش بيرمي استثناء على التطبيق،
/// ومش بيمنع فتح التطبيق ولا القراءة.
library;

import 'package:flutter/foundation.dart';

import '../account/account_service.dart';
import 'local_sync_store.dart';
import 'sync_models.dart';
import 'sync_repository.dart';

/// حالة المزامنة اللي الواجهة بتعرضها.
enum SyncStatus {
  /// مفيش حساب: كل حاجة على الجهاز، وده وضع عادي مش خطأ.
  signedOut,

  /// شغالة دلوقتي.
  running,

  /// آخر مرة نجحت.
  ok,

  /// مفيش نت: هنعيد لوحدنا لما يرجع.
  offline,

  /// حصل خطأ تاني.
  failed,
}

class SyncService extends ChangeNotifier {
  SyncService({
    required this.repository,
    required this.account,
    required this.local,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final SyncRepository repository;
  final AccountService account;
  final LocalSyncStore local;
  final DateTime Function() _clock;

  static const String quranDoc = 'quran';
  static const String tasbihDoc = 'tasbih';
  static const String fastingDoc = 'fasting';
  static const String adhkarDoc = 'adhkar';

  /// المستندات اللي بتتزامن. أي حاجة تانية (حجم الخط، القارئ، آخر موضع
  /// للقبلة، إعدادات الواجهة) بتفضل على الجهاز.
  static const List<String> documents = <String>[quranDoc, tasbihDoc, fastingDoc, adhkarDoc];

  SyncStatus _status = SyncStatus.signedOut;
  DateTime? _lastSuccess;
  String? _error;
  bool _running = false;

  SyncStatus get status => _status;
  DateTime? get lastSuccess => _lastSuccess;
  String? get error => _error;
  bool get isRunning => _running;

  /// بيزامن كل حاجة مرة واحدة. مبيرميش استثناء أبداً.
  Future<SyncStatus> syncNow() async {
    if (_running) return _status;
    final AccountUser? user = account.current;
    if (user == null) {
      _status = SyncStatus.signedOut;
      notifyListeners();
      return _status;
    }
    _running = true;
    _status = SyncStatus.running;
    notifyListeners();
    try {
      await _syncQuran(user.uid);
      await _syncTasbih(user.uid);
      await _syncFasting(user.uid);
      await _syncAdhkar(user.uid);
      _status = SyncStatus.ok;
      _lastSuccess = _clock();
      _error = null;
    } on SyncUnavailable catch (error) {
      _status = SyncStatus.offline;
      _error = error.reason;
    } catch (error) {
      _status = SyncStatus.failed;
      _error = error.toString();
    } finally {
      _running = false;
      notifyListeners();
    }
    return _status;
  }

  Future<void> _syncQuran(String uid) async {
    final QuranSync localState = local.readQuran();
    final Map<String, dynamic>? remote = await repository.pull(uid: uid, docId: quranDoc);
    if (remote == null) {
      if (localState.isEmpty) return;
      await repository.push(uid: uid, docId: quranDoc, data: localState.toJson());
      return;
    }
    final QuranSync merged = localState.merge(QuranSync.fromJson(remote));
    await local.writeQuran(merged);
    await repository.push(uid: uid, docId: quranDoc, data: merged.toJson());
  }

  Future<void> _syncTasbih(String uid) async {
    final TasbihSync localState = local.readTasbih();
    final Map<String, dynamic>? remote = await repository.pull(uid: uid, docId: tasbihDoc);
    if (remote == null) {
      if (localState.isEmpty) return;
      await repository.push(uid: uid, docId: tasbihDoc, data: localState.toJson());
      return;
    }
    final TasbihSync merged = localState.merge(TasbihSync.fromJson(remote));
    await local.writeTasbih(merged);
    await repository.push(uid: uid, docId: tasbihDoc, data: merged.toJson());
  }

  Future<void> _syncFasting(String uid) async {
    final FastingSync localState = local.readFasting();
    final Map<String, dynamic>? remote = await repository.pull(uid: uid, docId: fastingDoc);
    if (remote == null) {
      if (localState.isEmpty) return;
      await repository.push(uid: uid, docId: fastingDoc, data: localState.toJson());
      return;
    }
    final FastingSync merged = localState.merge(FastingSync.fromJson(remote));
    await local.writeFasting(merged);
    await repository.push(uid: uid, docId: fastingDoc, data: merged.toJson());
  }

  Future<void> _syncAdhkar(String uid) async {
    final AdhkarSync localState = local.readAdhkar();
    final Map<String, dynamic>? remote = await repository.pull(uid: uid, docId: adhkarDoc);
    if (remote == null) {
      if (localState.isEmpty) return;
      await repository.push(uid: uid, docId: adhkarDoc, data: localState.toJson());
      return;
    }
    final AdhkarSync merged = localState.merge(AdhkarSync.fromJson(remote));
    await local.writeAdhkar(merged);
    await repository.push(uid: uid, docId: adhkarDoc, data: merged.toJson());
  }
}
