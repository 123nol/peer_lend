import 'dart:async';

import '../../../core/providers/lending_providers.dart';
import '../../../core/widgets/service_feedback.dart';
import '../../../core/widgets/ui.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/offer.dart';
import 'repayment_preview_provider.dart';

class OfferFormScreen extends ConsumerStatefulWidget {
  const OfferFormScreen({super.key, this.offerId});
  final String? offerId;
  @override
  ConsumerState<OfferFormScreen> createState() => _OfferFormScreenState();
}

class _OfferFormScreenState extends ConsumerState<OfferFormScreen> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _rate = TextEditingController(text: '0');
  final _months = TextEditingController(text: '3');
  Offer? _openedOffer;
  final _operationIds = <(String, LoanTerms), String>{};
  bool _previewing = false;

  (String, String, String) get _previewInput =>
      (_amount.text, _rate.text, _months.text);

  @override
  void dispose() {
    _amount.dispose();
    _rate.dispose();
    _months.dispose();
    super.dispose();
  }

  Future<void> _loadPreview() async {
    if (_previewing || _form.currentState?.validate() != true) return;
    final input = _previewInput;
    setState(() => _previewing = true);
    try {
      final preview = await ref
          .read(repaymentPreviewRepositoryProvider)
          .preview(
            principalMinor: parseMinor(input.$1)!,
            annualRateBps: parseMinor(input.$2)!,
            months: int.parse(input.$3),
          );
      if (!mounted || _previewInput != input) return;
      final total = (preview.totalMinor / 100).toStringAsFixed(2);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Total repayment: $total birr')));
    } catch (error) {
      if (!mounted || _previewInput != input) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is TimeoutException
                ? 'The service may still be starting. Try again in a moment.'
                : 'Could not load preview. Try again.',
          ),
          action: SnackBarAction(
            label: 'Retry preview',
            onPressed: () {
              if (mounted) _loadPreview();
            },
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _previewing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider);
    final offerId = widget.offerId;
    final read = offerId == null
        ? const AsyncData<Offer?>(null)
        : ref.watch(visibleOfferProvider(offerId));
    final actionKey = 'offer:${widget.offerId ?? 'new'}';
    final pending = ref
        .watch(pendingLendingActionsProvider)
        .contains(actionKey);
    if (widget.offerId != null && (read.hasError || !read.hasValue)) {
      return PageBody(
        title: 'Edit your offer.',
        subtitle: '',
        back: '/offers',
        children: [
          readStatus(
            read,
            () => ref.read(retryOfferProvider)(offerId!),
            'the offer',
          ),
        ],
      );
    }
    final existing = read.value;
    if (widget.offerId != null &&
        (existing == null ||
            existing.lenderId != user?.id ||
            existing.status != OfferStatus.available)) {
      return const MissingRecord(back: '/offers');
    }
    if (existing != null && _openedOffer == null) {
      _openedOffer = existing;
      _amount.text = (existing.terms.principalMinor / 100).toStringAsFixed(2);
      _rate.text = (existing.terms.annualRateBps / 100).toStringAsFixed(2);
      _months.text = '${existing.terms.termMonths}';
    }
    return PageBody(
      title: widget.offerId == null ? 'Make an offer.' : 'Edit your offer.',
      subtitle: 'Set simple, transparent terms for your community.',
      back: '/offers',
      children: [
        Panel(
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Principal amount (ETB)',
                    helperText: '1–1,000,000 ETB · up to two decimal places',
                  ),
                  validator: (v) {
                    final n = parseMinor(v ?? '');
                    return n == null || n < 100 || n > 100000000
                        ? 'Enter an amount from 1 to 1,000,000'
                        : null;
                  },
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _rate,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Annual interest rate (%)',
                    helperText: 'Simple interest, from 0% to 100%',
                  ),
                  validator: (v) {
                    final n = parseMinor(v ?? '');
                    return n == null || n > 10000
                        ? 'Enter a rate from 0 to 100'
                        : null;
                  },
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _months,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Repayment term (months)',
                    helperText: '1–60 monthly instalments',
                  ),
                  validator: (v) {
                    final n = int.tryParse(v ?? '');
                    return n == null || n < 1 || n > 60
                        ? 'Enter 1 to 60 months'
                        : null;
                  },
                ),
                const SizedBox(height: 28),
                OutlinedButton(
                  onPressed: pending || _previewing ? null : _loadPreview,
                  child: Text(
                    _previewing ? 'Loading preview…' : 'Preview repayment',
                  ),
                ),
                FilledButton(
                  onPressed: pending || user == null
                      ? null
                      : () {
                          if (!_form.currentState!.validate()) return;
                          final terms = LoanTerms(
                            principalMinor: parseMinor(_amount.text)!,
                            annualRateBps: parseMinor(_rate.text)!,
                            termMonths: int.parse(_months.text),
                          );
                          runLendingAction(
                            context,
                            () => ref
                                .read(pendingLendingActionsProvider.notifier)
                                .run(
                                  actionKey,
                                  () => ref
                                      .read(lendingCommandsProvider)
                                      .publish(
                                        terms,
                                        operationId: _operationIds.putIfAbsent((
                                          user.id,
                                          terms,
                                        ), newOperationId),
                                        existing: _openedOffer,
                                      ),
                                ),
                            (id) {
                              notify(
                                context,
                                'Offer saved. Review your repayment preview below.',
                              );
                              context.go('/offers/$id');
                            },
                          );
                        },
                  child: Text(
                    widget.offerId == null ? 'Publish offer' : 'Save changes',
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
