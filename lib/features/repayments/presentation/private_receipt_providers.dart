// Generated with ChatGPT; team review pending.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_controller.dart';
import '../data/receipts/receipt_vault.dart';
import '../domain/private_receipt.dart';

final receiptStoreProvider = Provider<ReceiptStore>(
  (ref) => MemoryReceiptStore(),
);
final receiptCameraProvider = Provider<ReceiptCamera>(
  (ref) => const UnavailableReceiptCamera(),
);

final receiptVaultProvider = Provider<ReceiptVault>(
  (ref) => ReceiptVault(ref.watch(receiptStoreProvider)),
);

// Keep the Auth listener outside the vault provider: Auth must be able to
// call the vault's cleanup without introducing a circular provider dependency.
final receiptSessionLifecycleProvider = Provider<void>((ref) {
  final vault = ref.watch(receiptVaultProvider);
  ref.listen(authProvider.select((user) => user?.id), (_, uid) {
    // Explicit sign-out awaits cleanup in the auth controller. SDK-driven
    // changes also revoke the old session and request cleanup immediately.
    unawaited(vault.activate(uid).catchError((Object _) {}));
  }, fireImmediately: true);
});

final privateReceiptProvider = FutureProvider.autoDispose
    .family<PrivateReceipt?, ReceiptKey>((ref, key) {
      if (ref.watch(authProvider.select((user) => user?.id)) != key.uid) {
        return null;
      }
      return ref
          .watch(receiptVaultProvider)
          .sessionFor(key.uid)
          ?.read(key.loanId, key.repaymentId);
    });
