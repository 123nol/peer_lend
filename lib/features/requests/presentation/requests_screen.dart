import '../../../core/providers/lending_providers.dart';
import '../../../core/widgets/service_feedback.dart';
import '../../../core/widgets/ui.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../offers/domain/repayment_calculator.dart';
import '../domain/loan_request.dart';

class RequestsScreen extends ConsumerWidget {
  const RequestsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ref.watch(visibleRequestsProvider);
    final requests = read.value ?? [];
    final pending = ref.watch(pendingLendingActionsProvider);
    final loanBook = ref.watch(visibleLoanBookProvider);
    final user = ref.watch(authProvider);
    return PageBody(
      title: 'A shared decision.',
      subtitle: 'Request → lender approval → borrower confirmation.',
      children: [
        DataState(
          child: read.hasError || !read.hasValue
              ? readStatus(read, ref.read(retryRequestsProvider), 'requests')
              : requests.isEmpty
              ? EmptyMessage(
                  title: 'No requests yet',
                  message: 'Requests you send or receive will appear here.',
                  action: FilledButton(
                    onPressed: () => context.go('/offers'),
                    child: const Text('Browse offers'),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final request in requests.reversed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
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
                                    request.lenderId == user?.id
                                        ? 'From ${request.borrowerName}'
                                        : 'Your request',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge,
                                  ),
                                  StatusPill(request.status.name),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Text(
                                money(request.termsSnapshot.principalMinor),
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${request.termsSnapshot.annualRateBps / 100}% annual · ${request.termsSnapshot.termMonths} months',
                              ),
                              Text(
                                'Agreed total: ${money(RepaymentCalculator.total(request.termsSnapshot))}',
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Requested ${shortDate(request.createdAt)} · Terms snapshot',
                              ),
                              const SizedBox(height: 20),
                              if (request.status == RequestStatus.pending &&
                                  request.lenderId == user?.id)
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 8,
                                  children: [
                                    FilledButton(
                                      onPressed: pending.contains(request.id)
                                          ? null
                                          : () => _decide(
                                              context,
                                              ref,
                                              request,
                                              approve: true,
                                            ),
                                      child: const Text('Approve'),
                                    ),
                                    OutlinedButton(
                                      onPressed: pending.contains(request.id)
                                          ? null
                                          : () => _decide(
                                              context,
                                              ref,
                                              request,
                                              approve: false,
                                            ),
                                      child: const Text('Decline'),
                                    ),
                                  ],
                                )
                              else if (request.status ==
                                      RequestStatus.approved &&
                                  request.borrowerId == user?.id)
                                FilledButton(
                                  onPressed: pending.contains(request.id)
                                      ? null
                                      : () => runLendingAction(
                                          context,
                                          () => ref
                                              .read(
                                                pendingLendingActionsProvider
                                                    .notifier,
                                              )
                                              .run(
                                                request.id,
                                                () => ref
                                                    .read(
                                                      lendingCommandsProvider,
                                                    )
                                                    .confirm(request.id),
                                              ),
                                          (id) {
                                            ref.read(refreshLoansProvider)();
                                            context.go('/loans/$id');
                                          },
                                        ),
                                  child: const Text(
                                    'Confirm terms & create loan',
                                  ),
                                )
                              else if (request.status ==
                                  RequestStatus.confirmed)
                                if (loanBook.hasError || !loanBook.hasValue)
                                  readStatus(
                                    loanBook,
                                    ref.read(refreshLoansProvider),
                                    'the confirmed loan',
                                  )
                                else if (!loanBook.requireValue.snapshot.loans
                                    .any(
                                      (item) =>
                                          item.loan.requestId == request.id,
                                    ))
                                  TextButton(
                                    onPressed: ref.read(refreshLoansProvider),
                                    child: const Text(
                                      'Confirmed loan unavailable. Refresh',
                                    ),
                                  )
                                else
                                  OutlinedButton(
                                    onPressed: () {
                                      final loan = loanBook
                                          .requireValue
                                          .snapshot
                                          .loans
                                          .firstWhere(
                                            (item) =>
                                                item.loan.requestId ==
                                                request.id,
                                          )
                                          .loan;
                                      context.push('/loans/${loan.id}');
                                    },
                                    child: const Text('View confirmed loan'),
                                  )
                              else
                                Text(
                                  request.status == RequestStatus.declined
                                      ? 'This request was declined. You can browse other offers.'
                                      : 'Waiting for the other participant.',
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Future<void> _decide(
    BuildContext context,
    WidgetRef ref,
    LoanRequest request, {
    required bool approve,
  }) => runLendingAction(
    context,
    () => ref.read(pendingLendingActionsProvider.notifier).run(
      request.id,
      () async {
        await ref
            .read(lendingCommandsProvider)
            .decide(request.id, approve: approve);
        return true;
      },
    ),
    (_) => notify(
      context,
      approve
          ? 'Approved. Waiting for borrower confirmation.'
          : 'Request declined.',
    ),
  );
}
