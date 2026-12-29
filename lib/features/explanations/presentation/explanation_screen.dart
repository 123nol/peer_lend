import '../../../core/providers/lending_providers.dart';
import '../../../core/widgets/service_feedback.dart';
import '../../../core/widgets/ui.dart';
import '../../offers/presentation/offer_widgets.dart';
import '../../settings/presentation/preferences_controller.dart';
import 'explanation_consent.dart';
import 'explanation_controller.dart';

class ExplanationScreen extends ConsumerWidget {
  const ExplanationScreen({super.key, required this.offerId});
  final String offerId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ref.watch(visibleOfferProvider(offerId));
    if (read.hasError || !read.hasValue) {
      return PageBody(
        title: 'Understand the numbers.',
        subtitle: '',
        back: '/offers',
        children: [
          readStatus(
            read,
            () => ref.read(retryOfferProvider)(offerId),
            'the offer',
          ),
        ],
      );
    }
    final offer = read.requireValue;
    if (offer == null) return const MissingRecord(back: '/offers');
    final consent = ref.watch(preferencesProvider).aiConsent;
    return PageBody(
      title: 'Understand the numbers.',
      subtitle: 'Optional AI explanation',
      back: '/offers/$offerId',
      children: [
        DataState(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TermsPanel(terms: offer.terms),
              const SizedBox(height: 24),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.auto_awesome_outlined,
                      color: Color(0xFF176B58),
                    ),
                    const SizedBox(height: 12),
                    const ExplanationConsent(),
                    if (consent) ...[
                      const Divider(),
                      ref
                          .watch(explanationProvider(offerId))
                          .when(
                            skipLoadingOnRefresh: false,
                            data: (result) => Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  result.isAi
                                      ? 'AI-selected wording · Check the calculated schedule'
                                      : 'AI unavailable · Calculated on this device',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  result.text,
                                  style: const TextStyle(height: 1.7),
                                ),
                                if (!result.isAi)
                                  TextButton(
                                    onPressed: () => ref.invalidate(
                                      explanationProvider(offerId),
                                    ),
                                    child: const Text('Retry explanation'),
                                  ),
                              ],
                            ),
                            loading: () => const Center(
                              child: CircularProgressIndicator(),
                            ),
                            error: (e, st) => Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Explanation unavailable. Simple interest = principal × annual rate × months / 12. The repayment schedule below remains available.',
                                ),
                                TextButton(
                                  onPressed: () => ref.invalidate(
                                    explanationProvider(offerId),
                                  ),
                                  child: const Text('Retry explanation'),
                                ),
                              ],
                            ),
                          ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const SectionTitle('Calculated schedule'),
              SchedulePreview(terms: offer.terms),
              const SizedBox(height: 16),
              const Text(
                'For learning only. This is not financial advice. Check the calculated schedule for exact amounts.',
              ),
            ],
          ),
        ),
      ],
    );
  }
}
