/// قسم الحساب والمزامنة في الإعدادات.
///
/// بيظهر بس لما الحساب يكون متاح فعلاً على الجهاز. التطبيق من غيره شغال
/// عادي، وده الوضع الافتراضي.
library;

import 'package:material_ui/material_ui.dart';

import '../../account/account_runtime.dart';
import '../../account/account_service.dart';
import '../../account/firebase_account_service.dart' show AccountException;
import '../../app/theme/reda_theme.dart';
import '../../app/widgets/reda_card.dart';
import '../../sync/sync_service.dart';

class AccountSection extends StatefulWidget {
  const AccountSection({super.key});

  @override
  State<AccountSection> createState() => _AccountSectionState();
}

class _AccountSectionState extends State<AccountSection> {
  AccountUser? _user;
  bool _busy = false;
  String? _message;

  AccountRuntime? get _runtime => AccountRuntime.instance;

  @override
  void initState() {
    super.initState();
    final AccountRuntime? runtime = _runtime;
    if (runtime == null) return;
    _user = runtime.account.current;
    runtime.account.changes.listen((AccountUser? user) {
      if (mounted) setState(() => _user = user);
    });
    runtime.sync.addListener(_onSyncChanged);
  }

  @override
  void dispose() {
    _runtime?.sync.removeListener(_onSyncChanged);
    super.dispose();
  }

  void _onSyncChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _signIn() async {
    final AccountRuntime? runtime = _runtime;
    if (runtime == null) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final AccountLinkOutcome outcome = await runtime.account.signInWithGoogle();
      await runtime.sync.syncNow();
      if (!mounted) return;
      setState(() {
        _message = switch (outcome) {
          AccountLinkOutcome.linked => 'تم الدخول، وحلقاتك على الجهاز ده فضلت معاك زي ما هي.',
          AccountLinkOutcome.existingAccount =>
            'تم الدخول على حسابك الموجود، وحلقاتك اللي عليه رجعتلك.',
          AccountLinkOutcome.signedIn => 'تم الدخول. بياناتك هتتزامن لوحدها.',
        };
      });
    } on AccountException catch (error) {
      if (mounted) setState(() => _message = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    final AccountRuntime? runtime = _runtime;
    if (runtime == null) return;
    setState(() => _busy = true);
    await runtime.account.signOut();
    if (mounted) {
      setState(() {
        _busy = false;
        _message = 'خرجت. بياناتك على الجهاز زي ما هي.';
      });
    }
  }

  Future<void> _syncNow() async {
    final AccountRuntime? runtime = _runtime;
    if (runtime == null) return;
    setState(() => _busy = true);
    final SyncStatus status = await runtime.sync.syncNow();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = switch (status) {
        SyncStatus.ok => 'تمت المزامنة.',
        SyncStatus.offline => 'مفيش نت دلوقتي. هنعيد لوحدنا لما يرجع.',
        SyncStatus.failed => 'المزامنة ما تمتش. بياناتك على الجهاز زي ما هي.',
        SyncStatus.signedOut => 'سجّل الدخول الأول عشان تزامن.',
        SyncStatus.running => 'المزامنة شغالة...',
      };
    });
  }

  String _statusLine() {
    final AccountRuntime? runtime = _runtime;
    if (runtime == null) return '';
    final DateTime? last = runtime.sync.lastSuccess;
    if (last == null) return 'لسه ما اتزامنتش.';
    final String hh = last.hour.toString().padLeft(2, '0');
    final String mm = last.minute.toString().padLeft(2, '0');
    return 'آخر مزامنة: ${last.day}/${last.month} $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final AccountRuntime? runtime = _runtime;
    if (runtime == null) return const SizedBox.shrink();
    final AccountUser? user = _user;
    final bool googleAvailable = runtime.account.googleSignInAvailable;

    return RedaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'الحساب والمزامنة',
            style: TextStyle(color: RedaColors.ink, fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          if (user == null || user.isAnonymous) ...<Widget>[
            const Text(
              'بياناتك دلوقتي على الجهاز ده بس. لو دخلت بحساب Google، حلقاتك '
              'وعلاماتك وعدّادك هتفضل معاك لو غيّرت الموبايل.',
              style: TextStyle(color: RedaColors.muted, fontSize: 12.5, height: 1.8),
            ),
            if (googleAvailable) ...<Widget>[
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _busy ? null : _signIn,
                style: FilledButton.styleFrom(backgroundColor: RedaColors.gold),
                child: Text(_busy ? '...' : 'الدخول بحساب Google'),
              ),
            ],
          ] else ...<Widget>[
            Text(
              user.label,
              style: const TextStyle(color: RedaColors.ink, fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              _statusLine(),
              style: const TextStyle(color: RedaColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                OutlinedButton(
                  onPressed: _busy ? null : _syncNow,
                  child: const Text('زامن دلوقتي'),
                ),
                const SizedBox(width: 10),
                TextButton(
                  onPressed: _busy ? null : _signOut,
                  child: const Text('خروج', style: TextStyle(color: RedaColors.muted)),
                ),
              ],
            ),
          ],
          if (_message != null) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              _message!,
              style: const TextStyle(color: RedaColors.gold, fontSize: 12, height: 1.7),
            ),
          ],
        ],
      ),
    );
  }
}
