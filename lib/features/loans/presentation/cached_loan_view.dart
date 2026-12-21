// Drafted with ChatGPT. Student review and verification required before submission.
import '../../../core/widgets/ui.dart';
import '../data/local/cached_loan_reader.dart';

Widget cachedLoanStatus({
  required String title,
  String? back,
  required AsyncValue<LoanRead> read,
  required VoidCallback retry,
}) => PageBody(
  title: title,
  subtitle: 'Loan records',
  back: back,
  children: [
    if (read.hasError)
      Panel(
        child: Column(
          children: [
            const Text('Loan records could not be loaded.'),
            TextButton(onPressed: retry, child: const Text('Retry')),
          ],
        ),
      )
    else
      const Center(
        child: CircularProgressIndicator(semanticsLabel: 'Loading loans'),
      ),
  ],
);

class CachedLoanNotice extends StatelessWidget {
  const CachedLoanNotice(this.refreshedAt, {super.key});

  final DateTime refreshedAt;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Panel(
      child: Text(
        'Showing a saved copy from ${shortDate(refreshedAt.toLocal())}. '
        'Loan records are read-only until the connection returns.',
      ),
    ),
  );
}
