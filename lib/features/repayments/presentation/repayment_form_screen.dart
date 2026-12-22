import '../../../core/providers/lending_providers.dart';
import '../../../core/widgets/service_feedback.dart';
import '../../../core/widgets/ui.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/repayment_commands.dart';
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
    setState(() => _saving = true);
    try {
      final commands = ref.read(repaymentCommandsProvider);
      if (commands == null) {
        ref
            .read(repaymentsProvider.notifier)
            .record(
              loanId: loanId,
              instalmentId: instalmentId,
              amountMinor: amount,
              date: date,
              note: current.note,
              hasDemoReceipt: current.hasDemoReceipt,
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
        await commands.record(
          loanId: loanId,
          instalmentId: instalmentId,
          amountMinor: amount,
          paymentDate: submission.date,
          operationId: _operationIds.putIfAbsent(submission, newOperationId),
          note: submission.note,
        );
      }
      if (!mounted || ref.read(authProvider)?.id != userId) return;
      ref.read(refreshLoansProvider)();
      notify(context, 'Repayment recorded. Awaiting confirmation.');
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
    final usingService = ref.watch(repaymentCommandsProvider) != null;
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
                      labelText: 'Private receipt note (optional)',
                      alignLabelWithHint: true,
                    ),
                  ),
                  if (!usingService) ...[
                    const SizedBox(height: 12),
                    const SectionTitle('Receipt camera'),
                    const Text(
                      'Camera preview is simulated for Milestone 1. You can attach a sample receipt or keep a typed note. No photo is captured or saved.',
                    ),
                    const SizedBox(height: 12),
                    if (draft.hasDemoReceipt)
                      Container(
                        padding: const EdgeInsets.all(24),
                        color: const Color(0xFFF1F4EA),
                        child: const Column(
                          children: [
                            Icon(Icons.receipt_long_outlined, size: 40),
                            SizedBox(height: 8),
                            Text('SAMPLE RECEIPT · FICTIONAL'),
                            Text('For classroom demonstration only'),
                          ],
                        ),
                      ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _saving
                              ? null
                              : controller.toggleDemoReceipt,
                          icon: Icon(
                            draft.hasDemoReceipt
                                ? Icons.delete_outline
                                : Icons.camera_alt_outlined,
                          ),
                          label: Text(
                            draft.hasDemoReceipt
                                ? 'Remove sample receipt'
                                : 'Attach sample receipt',
                          ),
                        ),
                        TextButton(
                          onPressed: () => notify(
                            context,
                            'Camera access denied (simulation). Use the typed note instead.',
                          ),
                          child: const Text('Simulate permission denial'),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _saving ? null : () => _save(loan.id),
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
