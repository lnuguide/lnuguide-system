import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/form_submission_counts.dart';

void main() {
  test(
    'tracks totals across versions, additions, updates and removals',
    () async {
      final versions = StreamController<List<String>>();
      final first = StreamController<int>();
      final second = StreamController<int>();
      final events = <int>[];
      final stream = watchFormSubmissionTotals(
        versions.stream,
        (id) => id == '1' ? first.stream : second.stream,
      );
      final subscription = stream.listen(events.add);
      versions.add(['1', '2']);
      await Future<void>.delayed(Duration.zero);
      first.add(2);
      second.add(3);
      await Future<void>.delayed(Duration.zero);
      expect(events.last, 5);
      first.add(4);
      await Future<void>.delayed(Duration.zero);
      expect(events.last, 7);
      versions.add(['2']);
      await Future<void>.delayed(Duration.zero);
      expect(events.last, 3);
      await subscription.cancel();
      await versions.close();
      await first.close();
      await second.close();
    },
  );
}
