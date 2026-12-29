import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/demo_mode.dart';
import '../../../core/providers/lending_providers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../offers/domain/offer.dart';
import '../../offers/domain/repayment_calculator.dart';
import '../../settings/presentation/preferences_controller.dart';
import '../data/http_explanation_service.dart';
import '../domain/explanation_service.dart';

final explanationServiceProvider = Provider<ExplanationService?>((ref) {
  final api = ref.watch(authenticatedApiProvider);
  return api == null ? null : HttpExplanationService(api);
});

typedef Explanation = ({String text, bool isAi});

String _localExplanation(LoanTerms terms) {
  final interest = (RepaymentCalculator.interest(terms) / 100).toStringAsFixed(
    2,
  );
  final total = (RepaymentCalculator.total(terms) / 100).toStringAsFixed(2);
  return 'Simple interest uses the original amount and the annual rate '
      'for ${terms.termMonths} months. That adds $interest ETB in interest, '
      'for a total of $total ETB. The final payment includes any rounding remainder.';
}

final explanationProvider = FutureProvider.autoDispose
    .family<Explanation, String>((ref, offerId) async {
      final uid = ref.watch(authProvider.select((user) => user?.id));
      final consent = ref.watch(preferencesProvider.select((p) => p.aiConsent));
      if (!consent || uid == null) throw StateError('Consent is required.');
      final offer = ref.watch(visibleOfferProvider(offerId)).requireValue;
      if (offer == null) throw StateError('Offer not found.');
      final mode = ref.watch(demoModeProvider);
      final service = ref.watch(explanationServiceProvider);
      if (mode == DemoMode.normal && service != null) {
        try {
          final text = await service.explain(
            offer.terms,
            hasConsent: () =>
                ref.mounted &&
                ref.read(authProvider)?.id == uid &&
                ref.read(preferencesProvider).aiConsent &&
                ref.read(demoModeProvider) == DemoMode.normal,
          );
          return (text: text, isAi: true);
        } on Exception {
          // The schedule and local explanation need no network or provider.
        }
      }
      return (text: _localExplanation(offer.terms), isAi: false);
    });
