// Generated with ChatGPT; team review pending.
import '../../../core/widgets/ui.dart';
import '../domain/private_receipt.dart';
import 'private_receipt_providers.dart';

/// The loan screen renders only the current recorder's on-device attachment.
class PrivateReceiptView extends ConsumerStatefulWidget {
  const PrivateReceiptView({super.key, required this.receiptKey});

  final ReceiptKey receiptKey;

  @override
  ConsumerState<PrivateReceiptView> createState() => _PrivateReceiptViewState();
}

class _PrivateReceiptViewState extends ConsumerState<PrivateReceiptView> {
  bool _deleting = false;

  Future<void> _delete() async {
    if (_deleting) return;
    final key = widget.receiptKey;
    final session = ref.read(receiptVaultProvider).sessionFor(key.uid);
    if (session == null) return;
    setState(() => _deleting = true);
    try {
      final removed = await session.delete(key.loanId, key.repaymentId);
      if (!mounted || !session.active) return;
      ref.invalidate(privateReceiptProvider(key));
      if (removed) notify(context, 'Private receipt deleted.');
    } on Exception {
      if (mounted && session.active) {
        notify(context, 'Could not delete the private receipt. Try again.');
      }
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final receipt = ref.watch(privateReceiptProvider(widget.receiptKey));
    return receipt.when(
      skipLoadingOnRefresh: false,
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const Text('Private receipt could not be loaded.'),
      data: (value) {
        if (value == null || value.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Private receipt · only on this device'),
              if (value.note.isNotEmpty) Text(value.note),
              if (value.photo != null)
                Image.memory(
                  value.photo!,
                  height: 160,
                  fit: BoxFit.contain,
                  semanticLabel: 'Saved private receipt photo',
                  errorBuilder: (_, _, _) =>
                      const Text('Photo preview unavailable.'),
                ),
              TextButton.icon(
                onPressed: _deleting ? null : _delete,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete private receipt'),
              ),
            ],
          ),
        );
      },
    );
  }
}
