import '../../../core/providers/lending_providers.dart';
import '../../../core/widgets/ui.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../offers/presentation/offer_widgets.dart';
import '../../repayments/domain/repayment.dart';
import '../../repayments/domain/repayment_commands.dart';
import '../../repayments/presentation/repayment_commands_provider.dart';
import '../../repayments/presentation/private_receipt_view.dart';
import '../../repayments/presentation/repayment_controller.dart';
import 'cached_loan_view.dart';

class LoanDetailScreen extends ConsumerStatefulWidget {
  const LoanDetailScreen({super.key, required this.loanId});
  final String loanId;

  @override
  ConsumerState<LoanDetailScreen> createState() => _LoanDetailScreenState();
}

class _LoanDetailScreenState extends ConsumerState<LoanDetailScreen> {
  String get loanId => widget.loanId;
  final _confirming = <String>{};

  Future<void> _confirm(Repayment repayment) async {
    final read = ref.read(visibleLoanBookProvider);
    if (_confirming.contains(repayment.id) ||
        read.hasError ||
        read.value?.isStale != false) {
      return;
    }
    final userId = ref.read(authProvider)?.id;
    setState(() => _confirming.add(repayment.id));
    try {
      final commands = ref.read(repaymentCommandsProvider);
      if (commands == null) {
        ref.read(repaymentsProvider.notifier).confirm(repayment.id);
      } else {
        await commands.confirm(
          loanId: repayment.loanId,
          repaymentId: repayment.id,
        );
      }
      if (mounted && ref.read(authProvider)?.id == userId) {
        ref.read(refreshLoansProvider)();
        notify(context, 'Repayment confirmed.');
      }
    } on RepaymentCommandFailure catch (error) {
      if (mounted) notify(context, error.message);
    } on StateError catch (error) {
      if (mounted) notify(context, error.message);
    } finally {
      if (mounted) setState(() => _confirming.remove(repayment.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider);
    final read = ref.watch(visibleLoanBookProvider);
    if (read.hasError || !read.hasValue) {
      return cachedLoanStatus(
        title: 'Every step, in view.',
        back: '/home',
        read: read,
        retry: ref.read(refreshLoansProvider),
      );
    }
    final loaded = read.requireValue;
    final snapshot = loaded.find(loanId);
    if (snapshot == null) return const MissingRecord();
    final loan = snapshot.loan;
    final isStale = loaded.isStale;
    final repayments = snapshot.repayments;
    final balance = loanBalance(loan, repayments);
    final today = DateTime.now();
    return PageBody(
      title: 'Every step, in view.',
      subtitle: 'Loan $loanId · ${balance == 0 ? 'Completed' : 'Active'}',
      back: '/home',
      children: [
        if (isStale) CachedLoanNotice(loaded.snapshot.refreshedAt),
        DataState(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'REMAINING BALANCE',
                      style: TextStyle(letterSpacing: 1.5, fontSize: 11),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      money(balance),
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Only confirmed repayments reduce this balance.',
                    ),
                    if (balance > 0 && !isStale) ...[
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: () =>
                            context.push('/loans/$loanId/repayments/new'),
                        icon: const Icon(Icons.add),
                        label: const Text('Record repayment'),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const SectionTitle('Repayment schedule'),
              for (var index = 0; index < loan.instalments.length; index++)
                Builder(
                  builder: (context) {
                    final item = loan.instalments[index];
                    final paid = confirmedFor(repayments, item.id);
                    final pending = repayments.any(
                      (r) =>
                          r.instalmentId == item.id &&
                          r.status == ConfirmationStatus.pending,
                    );
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Panel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 12,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  'Instalment ${index + 1}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                StatusPill(
                                  paid == item.amountMinor
                                      ? 'Paid'
                                      : pending
                                      ? 'Awaiting confirmation'
                                      : item.isOverdueOn(today)
                                      ? 'Overdue'
                                      : 'Upcoming',
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              '${shortDate(item.dueDate)} · ${money(item.amountMinor)}',
                            ),
                            const SizedBox(height: 4),
                            Text('${money(paid)} confirmed'),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 24),
              const SectionTitle('Repayment activity'),
              if (repayments.isEmpty)
                const Panel(child: Text('No repayments recorded yet.')),
              for (final repayment in repayments.reversed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            Text(
                              money(repayment.amountMinor),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            StatusPill(repayment.status.name),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text('Recorded ${shortDate(repayment.recordedAt)}'),
                        if (repayment.note.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(repayment.note),
                          ),
                        if (user != null && repayment.recordedBy == user.id)
                          PrivateReceiptView(
                            key: ValueKey((user.id, repayment.id)),
                            receiptKey: (
                              uid: user.id,
                              loanId: repayment.loanId,
                              repaymentId: repayment.id,
                            ),
                          ),
                        if (repayment.hasDemoReceipt)
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Text(
                              'Sample receipt attached · simulated image',
                            ),
                          ),
                        if (!isStale &&
                            repayment.status == ConfirmationStatus.pending) ...[
                          const SizedBox(height: 12),
                          if (user != null && repayment.recordedBy != user.id)
                            FilledButton(
                              onPressed: _confirming.contains(repayment.id)
                                  ? null
                                  : () => _confirm(repayment),
                              child: Text(
                                _confirming.contains(repayment.id)
                                    ? 'Confirming…'
                                    : 'Confirm repayment',
                              ),
                            )
                          else
                            const Text(
                              'Waiting for the other participant to confirm.',
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              const SectionTitle('Confirmed terms'),
              TermsPanel(terms: loan.termsSnapshot),
            ],
          ),
        ),
      ],
    );
  }
}
