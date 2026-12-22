/// حالة شاشة الحلقات: تحميل، جاهز، مفيش اتصال، أو خطأ.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'circle_models.dart';
import 'circles_repository.dart';
import 'circles_service.dart';

/// الحالة العامة لشاشة الحلقات.
enum CirclesStatus {
  /// لسه بيجهّز.
  loading,

  /// جاهز، والبيانات من السيرفر.
  ready,

  /// اللي بيتعرض محفوظ على الجهاز، والسيرفر لسه ما بعتش نسخته.
  ///
  /// ده مش «مفيش اتصال»: الجهاز ممكن يكون متصل تمام، والمستندات دي هي
  /// اللي في الكاش المحلي وسيرفر Firestore لسه بيرد. الحالة دي بتتقال
  /// بصراحة، ومش بتنسب للجهاز عطل هو مش فيه.
  cached,

  /// طلب حقيقي فشل بسبب الشبكة — يعني السيرفر نفسه قال «مش قادر أوصل».
  offline,

  /// حصل خطأ، والرسالة في [CirclesController.errorMessage].
  error,
}

/// كل اللي شاشة الحلقات محتاجاه، من غير أي واجهة.
class CirclesController extends ChangeNotifier {
  CirclesController({
    CirclesRepository? repository,
    this.cacheGrace = const Duration(seconds: 8),
  }) : _repository = repository ?? defaultCirclesRepository();

  final CirclesRepository _repository;

  /// قد إيه بنستنى السيرفر يبعت نسخته قبل ما نقول للمستخدم إننا مش قادرين
  /// نوصله. الدقايق مش محتاجة أكتر من كده، والاتصال البطيء بياخد أقل.
  final Duration cacheGrace;

  Timer? _cacheTimer;
  bool _cacheStuck = false;
  String _openError = '';
  bool _openOffline = false;

  CirclesStatus _status = CirclesStatus.loading;
  String _errorMessage = '';
  String _displayName = '';
  String _uid = '';
  List<CircleSummary> _myCircles = const <CircleSummary>[];
  List<CircleSummary> _openCircles = const <CircleSummary>[];
  bool _openFailed = false;
  Circle? _circle;
  bool _circleFromCache = false;
  bool _busy = false;
  int? _busyJuz;
  StreamSubscription<CircleSnapshot>? _circleSub;
  StreamSubscription<List<CircleSummary>>? _listSub;
  StreamSubscription<List<CircleSummary>>? _openSub;
  bool _initialised = false;
  bool _disposed = false;

  CirclesStatus get status => _status;
  String get errorMessage => _errorMessage;
  String get displayName => _displayName;
  String get uid => _uid;
  List<CircleSummary> get myCircles => List<CircleSummary>.unmodifiable(_myCircles);

  /// الختمات العامة اللي أي حد يقدر يلاقيها وينضم ليها.
  List<CircleSummary> get openCircles => List<CircleSummary>.unmodifiable(_openCircles);

  /// هل قايمة الختمات المفتوحة محتاجة نت ومش جاية؟
  bool get openFailed => _openFailed;

  /// سبب فشل قايمة الختمات المفتوحة، لو فشلت.
  String get openError => _openError;

  /// هل فشل قايمة الختمات المفتوحة كان بسبب الشبكة؟
  bool get openOffline => _openOffline;

  /// هل اللي بيتعرض محفوظ، والسيرفر عدّى وقت الانتظار من غير ما يبعت؟
  bool get cacheStuck => _cacheStuck;

  Circle? get circle => _circle;
  bool get circleFromCache => _circleFromCache;
  bool get busy => _busy;
  int? get busyJuz => _busyJuz;

  /// هل المستخدم عنده اسم عرض محفوظ؟
  bool get hasDisplayName => _displayName.trim().length >= 2;

  void _set(CirclesStatus status, {String message = ''}) {
    _status = status;
    _errorMessage = message;
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// بيجهّز كل حاجة: تسجيل مجهول، اسم العرض، وقايمة الختمات.
  Future<void> init() async {
    if (_initialised) {
      return;
    }
    _initialised = true;
    _set(CirclesStatus.loading);
    try {
      _uid = await _repository.ensureSignedIn();
      _displayName = await _repository.displayName();
      _listSub = _repository.watchMyCircles().listen(
        (List<CircleSummary> list) {
          _myCircles = list;
          if (_status == CirclesStatus.loading) {
            _set(CirclesStatus.ready);
          } else if (!_disposed) {
            notifyListeners();
          }
        },
        onError: (Object error) => _fail(error),
      );
      _openSub = _repository.watchOpenCircles().listen(
        (List<CircleSummary> list) {
          _openCircles = list;
          _openFailed = false;
          _openError = '';
          _openOffline = false;
          if (!_disposed) {
            notifyListeners();
          }
        },
        onError: (Object error) {
          // قايمة الختمات المفتوحة زيادة، ومش لازم توقّف الشاشة لوحدها فشلت.
          // بس السبب الحقيقي بيتقال زي ما هو، مش بيتقفل على «مفيش نت».
          _openFailed = true;
          _openError = _messageOf(error);
          _openOffline = error is CirclesException && error.error == CirclesError.offline;
          if (!_disposed) {
            notifyListeners();
          }
        },
      );
      _set(CirclesStatus.ready);
    } catch (error) {
      _fail(error);
    }
  }

  void _fail(Object error) {
    _cacheTimer?.cancel();
    _cacheTimer = null;
    if (error is CirclesException) {
      if (error.error == CirclesError.offline) {
        _set(CirclesStatus.offline, message: error.message);
        return;
      }
      _set(CirclesStatus.error, message: error.message);
      return;
    }
    _set(CirclesStatus.error, message: 'حصلت مشكلة، والعملية ما تمتش.');
  }

  String _messageOf(Object error) {
    if (error is CirclesException) {
      return error.message;
    }
    return 'حصلت مشكلة، والقايمة ما جاتش.';
  }

  /// البيانات اللي وصلت محفوظة على الجهاز، والسيرفر لسه ما بعتش نسخته.
  ///
  /// ده مش دليل إن مفيش نت، فمفيش أي كلام عن الاتصال هنا. اللي بنعمله إننا
  /// بنستنى شوية، ولو السيرفر ما ردّش خالص بنقول إننا مش قادرين نوصله —
  /// وده كلام عن السيرفر، مش عن شبكة الجهاز.
  void _markCached() {
    if (_status == CirclesStatus.offline || _status == CirclesStatus.error) {
      // فشل حقيقي حصل بالفعل، وهو أقوى من إن البيانات محفوظة.
      return;
    }
    if (_status != CirclesStatus.cached) {
      _cacheStuck = false;
      _set(CirclesStatus.cached);
    }
    _cacheTimer?.cancel();
    _cacheTimer = Timer(cacheGrace, () {
      if (_disposed || _status != CirclesStatus.cached) {
        return;
      }
      _cacheStuck = true;
      notifyListeners();
    });
  }

  /// السيرفر بعت نسخته: الاتصال شغال، وأي كلام قديم عن الانقطاع بيتشال.
  void _markLive() {
    _cacheTimer?.cancel();
    _cacheTimer = null;
    _cacheStuck = false;
    if (_status == CirclesStatus.cached || _status == CirclesStatus.offline) {
      _set(CirclesStatus.ready);
    }
  }

  /// بيحفظ اسم العرض.
  Future<bool> saveDisplayName(String name) async {
    final String trimmed = name.trim();
    if (trimmed.length < 2) {
      _set(CirclesStatus.error, message: 'الاسم لازم يبقى حرفين على الأقل.');
      return false;
    }
    try {
      await _repository.setDisplayName(trimmed);
      _displayName = trimmed;
      _errorMessage = '';
      if (!_disposed) {
        notifyListeners();
      }
      return true;
    } catch (error) {
      _fail(error);
      return false;
    }
  }

  /// بينشئ ختمة. بيرجع الختمة الجديدة لو نجحت، وnull لو فشلت.
  Future<Circle?> createCircle(String name, {bool isPublic = false}) async {
    final String trimmed = name.trim();
    if (trimmed.length < 2) {
      _set(CirclesStatus.error, message: 'اسم الختمة لازم يبقى حرفين على الأقل.');
      return null;
    }
    if (!hasDisplayName) {
      _set(CirclesStatus.error, message: 'اكتب اسمك الأول عشان الناس تعرف مين بيقرأ.');
      return null;
    }
    _busy = true;
    if (!_disposed) {
      notifyListeners();
    }
    try {
      final Circle created = await _repository.createCircle(
        name: trimmed,
        displayName: _displayName,
        isPublic: isPublic,
      );
      _errorMessage = '';
      _status = CirclesStatus.ready;
      return created;
    } catch (error) {
      _fail(error);
      return null;
    } finally {
      _busy = false;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  /// بينضم بكود دعوة.
  Future<Circle?> joinByCode(String code) async {
    if (!hasDisplayName) {
      _set(CirclesStatus.error, message: 'اكتب اسمك الأول عشان الناس تعرف مين بيقرأ.');
      return null;
    }
    _busy = true;
    if (!_disposed) {
      notifyListeners();
    }
    try {
      final Circle joined = await _repository.joinByCode(
        code: code,
        displayName: _displayName,
      );
      _errorMessage = '';
      _status = CirclesStatus.ready;
      return joined;
    } catch (error) {
      _fail(error);
      return null;
    } finally {
      _busy = false;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  /// بينضم لختمة عامة من غير كود.
  Future<Circle?> joinPublic(String circleId) async {
    if (!hasDisplayName) {
      _set(CirclesStatus.error, message: 'اكتب اسمك الأول عشان الناس تعرف مين بيقرأ.');
      return null;
    }
    _busy = true;
    if (!_disposed) {
      notifyListeners();
    }
    try {
      final Circle joined = await _repository.joinPublic(
        circleId: circleId,
        displayName: _displayName,
      );
      _errorMessage = '';
      _status = CirclesStatus.ready;
      return joined;
    } catch (error) {
      _fail(error);
      return null;
    } finally {
      _busy = false;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  /// بيفتح حلقة ويبدأ يسمع تغييراتها.
  Future<void> openCircle(String circleId) async {
    await _circleSub?.cancel();
    _circle = null;
    _circleFromCache = false;
    if (!_disposed) {
      notifyListeners();
    }
    _circleSub = _repository.watchCircle(circleId).listen(
      (CircleSnapshot snapshot) {
        _circle = snapshot.circle;
        _circleFromCache = snapshot.fromCache;
        if (snapshot.fromCache) {
          _markCached();
        } else {
          _markLive();
        }
        if (!_disposed) {
          notifyListeners();
        }
      },
      onError: (Object error) => _fail(error),
    );
  }

  void closeCircle() {
    _circleSub?.cancel();
    _circleSub = null;
    _circle = null;
    _circleFromCache = false;
    _cacheTimer?.cancel();
    _cacheTimer = null;
    _cacheStuck = false;
    // «محفوظ» كانت حالة الختمة اللي اتقفلت، مش حالة القايمة اللي تحتها.
    // إنما «مفيش اتصال» فحصلت في طلب حقيقي، وبتفضل لحد ما السيرفر يرد تاني.
    if (_status == CirclesStatus.cached) {
      _status = CirclesStatus.ready;
      _errorMessage = '';
    }
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// بيحجز جزء. بيرجع true لو الحجز تم فعلاً على السيرفر.
  Future<bool> claim(int number) => _juzAction(number, () async {
        await _repository.claimJuz(
          circleId: _circle!.id,
          number: number,
          displayName: _displayName,
        );
      });

  /// بيفك حجز جزء.
  Future<bool> release(JuzSlot slot) => _juzAction(slot.number, () async {
        await _repository.releaseJuz(circleId: _circle!.id, slot: slot);
      });

  /// بيعلّم الجزء كمكتمل.
  Future<bool> markDone(JuzSlot slot) => _juzAction(slot.number, () async {
        await _repository.markJuzDone(circleId: _circle!.id, slot: slot);
      });

  Future<bool> _juzAction(int number, Future<void> Function() action) async {
    if (_circle == null) {
      _set(CirclesStatus.error, message: 'الحلقة لسه بتتحمّل، جرّب تاني بعد لحظة.');
      return false;
    }
    if (_busy) {
      return false;
    }
    _busy = true;
    _busyJuz = number;
    _errorMessage = '';
    if (!_disposed) {
      notifyListeners();
    }
    try {
      await action();
      return true;
    } catch (error) {
      _fail(error);
      return false;
    } finally {
      _busy = false;
      _busyJuz = null;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  /// كود دعوة الحلقة.
  Future<String?> inviteCode(String circleId) => _repository.inviteCode(circleId);

  /// هل المستخدم الحالي صاحب الحلقة المفتوحة؟
  bool get isOwner => _circle?.isOwner(_uid) ?? false;

  /// صاحب الحلقة بيحوّلها عامة أو خاصة.
  Future<bool> setVisibility(bool isPublic) => _membershipAction(
        (String circleId) => _repository.setVisibility(circleId: circleId, isPublic: isPublic),
        closeAfterwards: false,
      );

  /// خروج من الحلقة المفتوحة.
  Future<bool> leaveCircle() => _membershipAction(
        (String circleId) => _repository.leaveCircle(circleId),
        closeAfterwards: true,
      );

  /// حذف الحلقة المفتوحة: صاحبها بس.
  Future<bool> deleteCircle() => _membershipAction(
        (String circleId) => _repository.deleteCircle(circleId),
        closeAfterwards: true,
      );

  /// شيل عضو من الحلقة المفتوحة: صاحبها بس.
  Future<bool> removeMember(String memberUid) => _membershipAction(
        (String circleId) => _repository.removeMember(circleId: circleId, memberUid: memberUid),
        closeAfterwards: false,
      );

  Future<bool> _membershipAction(
    Future<void> Function(String circleId) action, {
    required bool closeAfterwards,
  }) async {
    final Circle? current = _circle;
    if (current == null) {
      _set(CirclesStatus.error, message: 'الحلقة لسه بتتحمّل، جرّب تاني بعد لحظة.');
      return false;
    }
    if (_busy) {
      return false;
    }
    _busy = true;
    _errorMessage = '';
    if (!_disposed) {
      notifyListeners();
    }
    try {
      await action(current.id);
      if (closeAfterwards) {
        // الحلقة بقت مش موجودة أو مش من حقنا نقراها، فمفيش معنى نفضل سامعينها.
        closeCircle();
        _status = CirclesStatus.ready;
      }
      return true;
    } catch (error) {
      _fail(error);
      return false;
    } finally {
      _busy = false;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  /// بيوقف كل الاستماعات.
  @override
  void dispose() {
    _disposed = true;
    _cacheTimer?.cancel();
    _cacheTimer = null;
    _circleSub?.cancel();
    _listSub?.cancel();
    _openSub?.cancel();
    super.dispose();
  }
}
