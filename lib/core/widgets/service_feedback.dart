import '../data/authenticated_api.dart';
import 'ui.dart';

Widget readStatus<T>(AsyncValue<T> state, VoidCallback retry, String item) {
  if (state.hasError) {
    return EmptyMessage(
      title: 'Could not load $item',
      message: 'Check your connection and account, then try again.',
      action: OutlinedButton(onPressed: retry, child: const Text('Try again')),
    );
  }
  return const Center(
    child: Padding(
      padding: EdgeInsets.all(24),
      child: CircularProgressIndicator(),
    ),
  );
}

Future<void> runLendingAction<T>(
  BuildContext context,
  Future<T?> Function() run,
  void Function(T) onSuccess,
) async {
  try {
    final result = await run();
    if (context.mounted && result != null) onSuccess(result);
  } on ApiFailure catch (failure) {
    if (context.mounted) notify(context, failure.message);
  } on StateError catch (failure) {
    if (context.mounted) notify(context, failure.message);
  } on ArgumentError catch (failure) {
    if (context.mounted) notify(context, '${failure.message}');
  }
}
