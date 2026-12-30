import 'dart:typed_data';

import '../../../core/providers/lending_providers.dart';
import '../../../core/widgets/service_feedback.dart';
import '../../../core/widgets/ui.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/repayment_commands.dart';
import '../domain/private_receipt.dart';
import 'private_receipt_providers.dart';
import 'repayment_commands_provider.dart';
import 'repayment_controller.dart';
import 'repayment_draft_controller.dart';

class RepaymentFormScreen extends ConsumerStatefulWidget {
  const RepaymentFormScreen({super.key, required this.loanId});
  final String loanId;
  @override
  ConsumerState<RepaymentFormScreen> createState() =>
      _RepaymentFormScreenState();
}

class _RepaymentFormScreenState extends ConsumerState<RepaymentFormScreen> {
  final _form = GlobalKey<FormState>();
  bool _saving = false;
  bool _capturing = false;
  Uint8List? _receiptPhoto;
  String _privateReceiptNote = '';
  CaptureStatus? _captureStatus;

  // Generated with ChatGPT; team review pending.
  // The result is valid only for this account/draft.
  Future<void> _capture() async {
    if (_saving || _capturing) return;
    final uid = ref.read(authProvider)?.id;
    if (uid == null) return;
    final session = ref.read(receiptVaultProvider).sessionFor(uid);
    if (session == null) return;
    final camera = ref.read(receiptCameraProvider);
    setState(() => _capturing = true);
    try {
      final result = await camera.capture();
      if (!mounted || !session.active || ref.read(authProvider)?.id != uid) {
        return;
      }
      setState(() {
        _captureStatus = result.status;
        if (result.status == CaptureStatus.captured && result.photo != null) {
          _receiptPhoto = result.photo;
        }
      });
    } on Exception {
      if (mounted && session.active) {
        setState(() => _captureStatus = CaptureStatus.failed);
      }
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  String? get _cameraMessage => switch (_captureStatus) {
    CaptureStatus.captured => 'Photo attached to this draft.',
    CaptureStatus.denied =>
      'Camera permission denied. Retry or use the private typed note.',
    CaptureStatus.permanentlyDenied => 'Camera permission is disabled. Open app settings or use the private typed note.',
    CaptureStatus.unavailable =>
      'No available camera. Use the private typed note.',
    CaptureStatus.cancelled =>
      'Capture cancelled. You can retry or use the private typed note.',
    CaptureStatus.failed =>
      'Could not capture the receipt. Retry or use the private typed note.',
    null => null,
  };
  final _operationIds =
      <
        ({
          String? userId,
          String loanId,
          String instalmentId,
          int amount,
          String date,
          String note,
        }),
        String
      >{};

  Future<void> _save(String loanId) async {
    final read = ref.read(visibleLoanBookProvider);
    if (_saving ||
        _capturing ||
        read.hasError ||
        read.value?.isStale != false ||
        !_form.currentState!.validate()) {
      return;
    }
    final current = ref.read(repaymentDraftProvider(loanId));
    final instalmentId = current.instalmentId;
    final amount = parseMinor(current.amount);
    final date = _parsedDate(current.paymentDate);
    if (instalmentId == null || amount == null || date == null) return;

    final userId = ref.read(authProvider)?.id;
    if (userId == null) return;
    final receiptSession = ref.read(receiptVaultProvider).sessionFor(userId);
    final receipt = PrivateReceipt(
      note: _privateReceiptNote.trim(),
      photo: _receiptPhoto,
    );
    setState(() => _saving = true);
    try {
      final commands = ref.read(repaymentCommandsProvider);
      final String repaymentId;
      if (commands == null) {
        repaymentId = ref
            .read(repaymentsProvider.notifier)
            .record(
              loanId: loanId,
              instalmentId: instalmentId,
              amountMinor: amount,
              date: date,
              note: current.note,
            );
      } else {
        final submission = (
          userId: userId,
          loanId: loanId,
          instalmentId: instalmentId,
          amount: amount,
          date: current.paymentDate,
          note: current.note.trim(),
        );
        repaymentId = await commands.record(
          loanId: loanId,
          instalmentId: instalmentId,
          amountMinor: amount,
          paymentDate: submission.date,
          operationId: _operationIds.putIfAbsent(submission, newOperationId),
          note: submission.note,
        );
      }
      if (!mounted || ref.read(authProvider)?.id != userId) return;
      // The server acknowledgment supplies the actual repayment ID.
      // A local storage failure must not turn a recorded repayment into a retry.
      var receiptSaved = receipt.isEmpty;
      if (!receipt.isEmpty && receiptSession != null) {
        try {
          receiptSaved = await receiptSession.save(
            loanId,
            repaymentId,
            receipt,
          );
        } on Exception {
          receiptSaved = false;
        }
      }
      if (!mounted || ref.read(authProvider)?.id != userId) return;
      ref.read(refreshLoansProvider)();
      notify(
        context,
        receiptSaved
            ? 'Repayment recorded. Awaiting confirmation.'
            : 'Repayment recorded, but the private receipt could not be saved.',
      );
      context.go('/loans/$loanId');
    } on RepaymentCommandFailure catch (error) {
      if (mounted) notify(context, error.message);
    } on ArgumentError catch (error) {
      if (mounted) notify(context, '${error.message}');
    } on StateError catch (error) {
      if (mounted) notify(context, error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  DateTime? _parsedDate(String text) {
    final parsed = DateTime.tryParse(text);
    return parsed != null && shortDate(parsed) == text ? parsed : null;
  }

  @override
  Widget build(BuildContext context) {
    final read = ref.watch(visibleLoanBookProvider);
    final uid = ref.watch(authProvider.select((user) => user?.id));
    ref.listen(authProvider.select((user) => user?.id), (old, next) {
      if (old != next) {
        setState(() {
          _receiptPhoto = null;
          _privateReceiptNote = '';
          _captureStatus = null;
        });
      }
    });
    final back = '/loans/${widget.loanId}';
    if (read.hasError || !read.hasValue) {
      return PageBody(
        title: 'Record a repayment.',
        subtitle: '',
        back: back,
        children: [
          readStatus(read, ref.read(refreshLoansProvider), 'the loan'),
        ],
      );
    }
    final loaded = read.requireValue;
    final snapshot = loaded.find(widget.loanId);
    if (snapshot == null) return const MissingRecord();
    if (loaded.isStale) {
      return PageBody(
        title: 'Record a repayment.',
        subtitle: '',
        back: back,
        children: const [
          EmptyMessage(
            title: 'Connection required',
            message: 'Reconnect to record a repayment.',
          ),
        ],
      );
    }
    final loan = snapshot.loan;
    final provider = repaymentDraftProvider(widget.loanId);
    final draft = ref.watch(provider);
    final controller = ref.read(provider.notifier);
    final repayments = snapshot.repayments;
    final available = loan.instalments
        .where(
          (i) =>
              repayments
                  .where((r) => r.loanId == loan.id && r.instalmentId == i.id)
                  .fold(0, (sum, r) => sum + r.amountMinor) <
              i.amountMinor,
        )
        .toList();
    final selectedId = available.any((item) => item.id == draft.instalmentId)
        ? draft.instalmentId
        : null;
    return PageBody(
      title: 'Record a repayment.',
      subtitle: 'The other participant will confirm this record.',
      back: '/loans/${widget.loanId}',
      children: [
        if (available.isEmpty)
          const EmptyMessage(
            title: 'Everything is recorded',
            message: 'All instalments are paid or awaiting confirmation.',
          )
        else
          Panel(
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: selectedId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Instalment'),
                    items: [
                      for (final item in available)
                        DropdownMenuItem(
                          value: item.id,
                          child: Text(
                            '${shortDate(item.dueDate)} · ${money(item.amountMinor)}',
                          ),
                        ),
                    ],
                    onChanged: _saving ? null : controller.selectInstalment,
                    validator: (v) => available.any((item) => item.id == v)
                        ? null
                        : 'Choose an instalment',
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    enabled: !_saving,
                    initialValue: draft.amount,
                    onChanged: controller.setAmount,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Amount (ETB)',
                    ),
                    validator: (v) => (parseMinor(v ?? '') ?? 0) <= 0
                        ? 'Enter a positive amount with at most two decimals'
                        : null,
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    enabled: !_saving,
                    initialValue: draft.paymentDate,
                    onChanged: controller.setPaymentDate,
                    keyboardType: TextInputType.datetime,
                    decoration: const InputDecoration(
                      labelText: 'Payment date',
                      hintText: 'YYYY-MM-DD',
                    ),
                    validator: (text) {
                      final date = _parsedDate(text ?? '');
                      return date == null ||
                              date.isBefore(DateTime(2000)) ||
                              date.isAfter(DateTime.now())
                          ? 'Enter a valid past or current date: YYYY-MM-DD'
                          : null;
                    },
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    enabled: !_saving,
                    initialValue: draft.note,
                    onChanged: controller.setNote,
                    maxLines: 3,
                    maxLength: 300,
                    decoration: const InputDecoration(
                      labelText: 'Shared repayment note (optional)',
                      helperText: 'Visible to both participants.',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const SectionTitle('Private receipt'),
                  const Text(
                    'Use a fictional receipt. Only this account on this device can view it. '
                    'It is not sent to the other participant, server, or AI and is cleared on sign-out. '
                    'Camera and persistent receipts are supported on Android; other platforms keep notes for this session only.',
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: ValueKey(uid),
                    enabled: !_saving,
                    initialValue: _privateReceiptNote,
                    onChanged: (value) => _privateReceiptNote = value,
                    maxLength: 300,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Private receipt note (optional)',
                      alignLabelWithHint: true,
                    ),
                  ),
                  if (_receiptPhoto != null)
                    Image.memory(
                      _receiptPhoto!,
                      semanticLabel: 'Private receipt photo preview',
                      height: 160,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) =>
                          const Text('Photo preview unavailable'),
                    ),
                  if (_cameraMessage != null)
                    Semantics(liveRegion: true, child: Text(_cameraMessage!)),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _saving || _capturing ? null : _capture,
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: Text(
                          _capturing ? 'Opening camera…' : 'Capture receipt',
                        ),
                      ),
                      if (_receiptPhoto != null)
                        TextButton(
                          onPressed: _saving || _capturing
                              ? null
                              : () => setState(() {
                                  _receiptPhoto = null;
                                  _captureStatus = null;
                                }),
                          child: const Text('Remove photo'),
                        ),
                      if (_captureStatus == CaptureStatus.permanentlyDenied)
                        TextButton(
                          onPressed: _saving || _capturing
                              ? null
                              : () async {
                                  final opened = await ref
                                      .read(receiptCameraProvider)
                                      .openPermissionSettings();
                                  if (!opened && context.mounted) {
                                    notify(
                                      context,
                                      'Could not open settings. Use the private typed note.',
                                    );
                                  }
                                },
                          child: const Text('Open camera settings'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _saving || _capturing
                        ? null
                        : () => _save(loan.id),
                    child: Text(_saving ? 'Saving…' : 'Save repayment record'),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
