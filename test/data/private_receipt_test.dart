// Generated with ChatGPT; team review pending.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:peer_lend/features/auth/presentation/auth_controller.dart';
import 'package:peer_lend/features/repayments/presentation/private_receipt_providers.dart';
import 'package:peer_lend/features/repayments/data/receipts/receipt_platform_native.dart';
import 'package:peer_lend/features/repayments/data/receipts/receipt_vault.dart';
import 'package:peer_lend/features/repayments/domain/private_receipt.dart';

void main() {
  const key = (uid: 'owner', loanId: '../loan', repaymentId: '../repayment');
  const other = (uid: 'other', loanId: '../loan', repaymentId: '../repayment');

  test(
    'private receipt persists locally, scopes each account, and can be deleted',
    () async {
      final root = await Directory.systemTemp.createTemp('receipt-test-');
      addTearDown(() => root.delete(recursive: true));
      final store = FileReceiptStore(root: () async => root);
      final receipt = PrivateReceipt(
        note: 'Fictional receipt',
        photo: Uint8List.fromList([1, 2, 3]),
      );
      await store.write(key, receipt);
      await store.write(other, const PrivateReceipt(note: 'Other user'));
      final reopened = FileReceiptStore(root: () async => root);
      expect((await reopened.read(key))?.note, 'Fictional receipt');
      expect((await reopened.read(key))?.photo, [1, 2, 3]);
      expect((await reopened.read(other))?.note, 'Other user');
      await reopened.delete(key);
      expect(await store.read(key), isNull);
      expect((await store.read(other))?.note, 'Other user');
      await reopened.clearAccount('other');
      expect(await store.read(other), isNull);
      // Encoded keys must not escape the app's receipt directory.
      expect(root.listSync().map((entity) => entity.path.split('/').last), [
        'private_receipts',
      ]);
    },
  );

  test(
    'sign-out invalidates old sessions and deletes only the outgoing account',
    () async {
      final store = MemoryReceiptStore();
      final vault = ReceiptVault(store);
      await store.write(other, const PrivateReceipt(note: 'Other user'));
      await vault.activate('owner');
      final owner = vault.sessionFor('owner')!;
      expect(
        await owner.save(
          key.loanId,
          key.repaymentId,
          const PrivateReceipt(note: 'Mine'),
        ),
        isTrue,
      );
      await vault.close('owner');
      expect(owner.active, isFalse);
      expect(await owner.read(key.loanId, key.repaymentId), isNull);
      expect(
        await owner.save(
          key.loanId,
          key.repaymentId,
          const PrivateReceipt(note: 'Late write'),
        ),
        isFalse,
      );
      expect(await store.read(key), isNull);
      await vault.activate('other');
      expect(vault.sessionFor('owner'), isNull);
      expect(
        (await vault.sessionFor('other')!.read(other.loanId, other.repaymentId))
            ?.note,
        'Other user',
      );
      await vault.activate('owner');
      expect(vault.sessionFor('owner')!.active, isTrue);
      expect(owner.active, isFalse);
      expect(await store.read(other), isNull);
      expect(
        await vault.sessionFor('owner')!.read(key.loanId, key.repaymentId),
        isNull,
      );
    },
  );

  test(
    'camera cache cleanup scope excludes unrelated files and directories',
    () async {
      final root = await Directory.systemTemp.createTemp('receipt-cache-');
      addTearDown(() => root.delete(recursive: true));
      final original = File(
        '${root.path}/141ecfae-121a-4d9c-8a41-a62afdf5102212345.jpg',
      );
      final scaled = File(
        '${root.path}/scaled_141ecfae-121a-4d9c-8a41-a62afdf5102212345.jpg',
      );
      final unrelated = File('${root.path}/unrelated.jpg');
      await original.writeAsBytes([1]);
      await scaled.writeAsBytes([2]);
      await unrelated.writeAsBytes([3]);
      await Directory(
        '${root.path}/140ecfae-121a-4d9c-8a41-a62afdf5102212345.jpg',
      ).create();
      expect(await cameraCacheFiles(root), {original.path, scaled.path});
    },
  );

  test('auth sign-out clears the actual receipt provider', () async {
    final store = MemoryReceiptStore();
    final container = ProviderContainer(
      overrides: [receiptStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);
    final auth = container.read(authProvider.notifier);
    await auth.signIn('abel@demo.test', 'demo1234');
    final uid = container.read(authProvider)!.id;
    container.read(receiptSessionLifecycleProvider);
    final vault = container.read(receiptVaultProvider);
    final session = vault.sessionFor(uid)!;
    final key = (uid: uid, loanId: 'real-loan', repaymentId: 'payment');
    await session.save(
      key.loanId,
      key.repaymentId,
      const PrivateReceipt(note: 'Private'),
    );
    expect(await store.read(key), isNotNull);
    await auth.signOut();
    expect(session.active, isFalse);
    expect(await store.read(key), isNull);
    await auth.signIn('sara@demo.test', 'demo1234');
    expect(vault.sessionFor(uid), isNull);
  });

  test('in-flight writes cannot recreate a receipt after sign-out', () async {
    final store = _BlockedStore();
    final vault = ReceiptVault(store);
    await vault.activate('owner');
    final old = vault.sessionFor('owner')!;
    final write = old.save(
      key.loanId,
      key.repaymentId,
      const PrivateReceipt(note: 'Late'),
    );
    await store.started.future;
    final close = vault.close('owner');
    expect(old.active, isFalse);
    store.release.complete();
    expect(await write, isFalse);
    await close;
    expect(await store.read(key), isNull);
  });
}

class _BlockedStore extends MemoryReceiptStore {
  final started = Completer<void>();
  final release = Completer<void>();

  @override
  Future<void> write(ReceiptKey key, PrivateReceipt receipt) async {
    started.complete();
    await release.future;
    await super.write(key, receipt);
  }
}
