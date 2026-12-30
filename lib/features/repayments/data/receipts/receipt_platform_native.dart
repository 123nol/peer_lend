// Generated with ChatGPT; team review pending.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../domain/private_receipt.dart';
import 'receipt_vault.dart';

const _maxPhotoBytes = 5 * 1024 * 1024;

ReceiptStore createReceiptStore({required bool isAndroid}) =>
    isAndroid ? FileReceiptStore() : MemoryReceiptStore();

ReceiptCamera createReceiptCamera({required bool isAndroid}) =>
    isAndroid ? AndroidReceiptCamera() : const UnavailableReceiptCamera();

/// The camera plugin returns an app-cache file, not a permanent receipt.
/// Read bounded bytes, then remove that file; the unsaved draft is memory-only.
class AndroidReceiptCamera implements ReceiptCamera {
  AndroidReceiptCamera({ImagePicker? picker})
    : _picker = picker ?? ImagePicker();
  final ImagePicker _picker;
  bool _busy = false;

  @override
  Future<ReceiptCapture> capture() async {
    if (_busy) return const ReceiptCapture(CaptureStatus.failed);
    _busy = true;
    Set<String>? before;
    try {
      final status = await Permission.camera.request();
      if (status.isPermanentlyDenied) {
        return const ReceiptCapture(CaptureStatus.permanentlyDenied);
      }
      if (!status.isGranted) {
        return const ReceiptCapture(CaptureStatus.denied);
      }
      before = await cameraCacheFiles(await getTemporaryDirectory());
      final photo = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
        requestFullMetadata: false,
      );
      if (photo == null) return const ReceiptCapture(CaptureStatus.cancelled);
      try {
        final length = await photo.length();
        if (length <= 0 || length > _maxPhotoBytes) {
          return const ReceiptCapture(CaptureStatus.failed);
        }
        final bytes = await photo.readAsBytes();
        if (bytes.isEmpty || bytes.length > _maxPhotoBytes) {
          return const ReceiptCapture(CaptureStatus.failed);
        }
        return ReceiptCapture(CaptureStatus.captured, photo: bytes);
      } finally {
        await _deleteTemporaryFile(photo.path);
      }
    } on PlatformException catch (error) {
      if (error.code == 'camera_access_denied') {
        return const ReceiptCapture(CaptureStatus.denied);
      }
      if (error.code == 'camera_access_denied_without_prompt') {
        return const ReceiptCapture(CaptureStatus.permanentlyDenied);
      }
      if (error.code == 'no_available_camera' ||
          error.code == 'camera_unavailable') {
        return const ReceiptCapture(CaptureStatus.unavailable);
      }
      return const ReceiptCapture(CaptureStatus.failed);
    } on Exception {
      return const ReceiptCapture(CaptureStatus.failed);
    } finally {
      try {
        if (before != null) {
          final current = await cameraCacheFiles(await getTemporaryDirectory());
          for (final path in current.difference(before)) {
            await _deleteTemporaryFile(path);
          }
        }
      } finally {
        _busy = false;
      }
    }
  }

  @override
  Future<bool> openPermissionSettings() => openAppSettings();
}

/// A system process restart during capture discards—not reattaches—the draft.
Future<void> discardLostCameraData({required bool isAndroid}) async {
  if (!isAndroid) return;
  try {
    final lost = await ImagePicker().retrieveLostData();
    for (final file in lost.files ?? const <XFile>[]) {
      await _deleteTemporaryFile(file.path);
    }
  } on Exception {
    // Lost data is never attached to a new draft/account.
  }
  // image_picker may return null on cancellation without returning its
  // temporary file path. This app only uses it for receipt camera captures.
  try {
    for (final path in await cameraCacheFiles(await getTemporaryDirectory())) {
      await _deleteTemporaryFile(path);
    }
  } on Exception {
    // Residual cache files remain app-private and are excluded from backup.
  }
}

/// image_picker_android 0.8.13 creates UUID-prefixed camera JPGs in the
/// app's cache (and scaled_ copies). Only enumerate these, not unrelated files.
Future<Set<String>> cameraCacheFiles(Directory directory) async {
  final pattern = RegExp(
    r'^(scaled_)?[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}[0-9]+\.jpg$',
    caseSensitive: false,
  );
  final paths = <String>{};
  await for (final entity in directory.list(followLinks: false)) {
    if (entity is File && pattern.hasMatch(entity.uri.pathSegments.last)) {
      paths.add(entity.path);
    }
  }
  return paths;
}

Future<void> _deleteTemporaryFile(String path) async {
  final file = File(path);
  if (await file.exists()) await file.delete();
}

/// JSON in an app-private support directory. Encode keys as path components
/// rather than trusting a remote repayment ID as a file path.
class FileReceiptStore implements ReceiptStore {
  FileReceiptStore({Future<Directory> Function()? root})
    : _root = root ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _root;

  String _component(String value) => base64Url.encode(utf8.encode(value));

  Future<Directory> _account(String uid) async {
    final root = await _root();
    return Directory('${root.path}/private_receipts/${_component(uid)}');
  }

  Future<File> _file(ReceiptKey key) async {
    final account = await _account(key.uid);
    return File(
      '${account.path}/${_component(key.loanId)}/${_component(key.repaymentId)}.json',
    );
  }

  @override
  Future<PrivateReceipt?> read(ReceiptKey key) async {
    final file = await _file(key);
    if (!await file.exists()) return null;
    if (await file.length() > 8 * 1024 * 1024) {
      throw const FormatException('Invalid receipt size.');
    }
    final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    final photo = json['photo'] as String?;
    return PrivateReceipt(
      note: json['note'] as String,
      photo: photo == null ? null : Uint8List.fromList(base64Decode(photo)),
    );
  }

  @override
  Future<void> write(ReceiptKey key, PrivateReceipt receipt) async {
    if (receipt.note.length > 300 ||
        (receipt.photo?.length ?? 0) > _maxPhotoBytes ||
        receipt.isEmpty) {
      throw const FormatException('Invalid receipt.');
    }
    final file = await _file(key);
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.tmp');
    try {
      await temp.writeAsString(
        jsonEncode({
          'note': receipt.note,
          'photo': receipt.photo == null ? null : base64Encode(receipt.photo!),
        }),
        flush: true,
      );
      await temp.rename(file.path);
    } finally {
      if (await temp.exists()) await temp.delete();
    }
  }

  @override
  Future<void> delete(ReceiptKey key) async {
    final file = await _file(key);
    if (await file.exists()) await file.delete();
    final temp = File('${file.path}.tmp');
    if (await temp.exists()) await temp.delete();
  }

  @override
  Future<void> clearAccount(String uid) async {
    final directory = await _account(uid);
    if (await directory.exists()) await directory.delete(recursive: true);
  }
}
