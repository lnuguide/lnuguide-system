import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/philippine_time.dart';

void main() {
  test('Manila selections map to UTC and display 12-hour PHT', () {
    final instant = manilaInstant(2026, 1, 1, 0, 5);
    expect(instant, DateTime.utc(2025, 12, 31, 16, 5));
    expect(formatManilaDateTime(instant), 'Jan 1, 2026 · 12:05 AM PHT');
    expect(
      formatManilaDateTime(manilaInstant(2026, 1, 1, 13, 30)),
      'Jan 1, 2026 · 1:30 PM PHT',
    );
  });
  test('deadline closes exactly at its instant', () {
    final deadline = DateTime.utc(2026, 1, 1);
    expect(
      formDeadlinePassed(
        deadline,
        deadline.subtract(const Duration(milliseconds: 1)),
      ),
      isFalse,
    );
    expect(formDeadlinePassed(deadline, deadline), isTrue);
    expect(
      formDeadlinePassed(
        deadline,
        deadline.add(const Duration(milliseconds: 1)),
      ),
      isTrue,
    );
  });
}
