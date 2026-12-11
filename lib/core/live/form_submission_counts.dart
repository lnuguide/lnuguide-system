import 'dart:async';

Stream<int> watchFormSubmissionTotals(
  Stream<List<String>> versionIds,
  Stream<int> Function(String versionId) watchVersionCount,
) {
  final controller = StreamController<int>();
  StreamSubscription<List<String>>? versions;
  final subscriptions = <String, StreamSubscription<int>>{};
  final counts = <String, int>{};
  var versionsLoaded = false;
  void emit() {
    if (versionsLoaded &&
        counts.length == subscriptions.length &&
        !controller.isClosed) {
      controller.add(counts.values.fold(0, (total, value) => total + value));
    }
  }

  controller.onListen = () {
    versions = versionIds.listen((ids) {
      final current = ids.toSet();
      for (final id in subscriptions.keys.toList()) {
        if (!current.contains(id)) {
          subscriptions.remove(id)?.cancel();
          counts.remove(id);
        }
      }
      for (final id in current) {
        if (!subscriptions.containsKey(id)) {
          subscriptions[id] = watchVersionCount(id).listen((count) {
            if (!subscriptions.containsKey(id)) return;
            counts[id] = count;
            emit();
          }, onError: controller.addError);
        }
      }
      versionsLoaded = true;
      emit();
    }, onError: controller.addError);
  };
  controller.onCancel = () async {
    await versions?.cancel();
    for (final subscription in subscriptions.values) {
      await subscription.cancel();
    }
  };
  return controller.stream;
}
