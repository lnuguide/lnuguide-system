import 'community_repository.dart';

DateTime manilaWallTime(DateTime instant) =>
    instant.toUtc().add(const Duration(hours: 8));

DateTime manilaInstant(int year, int month, int day, int hour, int minute) =>
    DateTime.utc(year, month, day, hour - 8, minute);

String formatManilaDateTime(DateTime instant) =>
    '${formatShortDateTime(manilaWallTime(instant))} PHT';

bool formDeadlinePassed(DateTime deadline, DateTime now) =>
    !now.isBefore(deadline);
