// Generated with ChatGPT; team review pending.
import '../../domain/private_receipt.dart';
import 'receipt_vault.dart';

ReceiptStore createReceiptStore({required bool isAndroid}) =>
    MemoryReceiptStore();

ReceiptCamera createReceiptCamera({required bool isAndroid}) =>
    const UnavailableReceiptCamera();

Future<void> discardLostCameraData({required bool isAndroid}) async {}
