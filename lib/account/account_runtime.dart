/// الحساب والمزامنة في التطبيق: مكان واحد بيجمعهم، ومحدش بيعتمد عليهم
/// عشان التطبيق يفتح. لو Firebase مش متاح، [instance] بيفضل null وكل حاجة
/// بتشتغل محلي زي ما هي.
library;

import '../sync/sync_service.dart';
import 'account_service.dart';

class AccountRuntime {
  AccountRuntime({required this.account, required this.sync});

  final AccountService account;
  final SyncService sync;

  static AccountRuntime? _instance;

  static AccountRuntime? get instance => _instance;

  static void install(AccountRuntime runtime) => _instance = runtime;

  static void reset() => _instance = null;
}
