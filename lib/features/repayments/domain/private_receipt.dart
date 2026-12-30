// Generated with ChatGPT; team review pending.
import 'dart:typed_data';

/// Local-only evidence. Never include this object in a lending API request.
class PrivateReceipt {
  const PrivateReceipt({this.note = '', this.photo});

  final String note;
  final Uint8List? photo;
  bool get isEmpty => note.trim().isEmpty && photo == null;
}

enum CaptureStatus {
  captured,
  denied,
  permanentlyDenied,
  unavailable,
  cancelled,
  failed,
}

class ReceiptCapture {
  const ReceiptCapture(this.status, {this.photo});

  final CaptureStatus status;
  final Uint8List? photo;
}

abstract interface class ReceiptCamera {
  Future<ReceiptCapture> capture();
  Future<bool> openPermissionSettings();
}

class UnavailableReceiptCamera implements ReceiptCamera {
  const UnavailableReceiptCamera();

  @override
  Future<ReceiptCapture> capture() async =>
      const ReceiptCapture(CaptureStatus.unavailable);

  @override
  Future<bool> openPermissionSettings() async => false;
}

typedef ReceiptKey = ({String uid, String loanId, String repaymentId});

abstract interface class ReceiptStore {
  Future<PrivateReceipt?> read(ReceiptKey key);
  Future<void> write(ReceiptKey key, PrivateReceipt receipt);
  Future<void> delete(ReceiptKey key);
  Future<void> clearAccount(String uid);
}
