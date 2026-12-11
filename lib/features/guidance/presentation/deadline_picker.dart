import 'package:flutter/material.dart';

import '../../../core/live/philippine_time.dart';

class DeadlinePicker extends StatelessWidget {
  const DeadlinePicker({
    super.key,
    required this.deadline,
    required this.onChanged,
  });
  final DateTime deadline;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final wall = manilaWallTime(deadline);
    final today = manilaWallTime(DateTime.now());
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        TextButton.icon(
          icon: const Icon(Icons.calendar_today),
          label: Text(
            'Date: ${wall.year}-${wall.month.toString().padLeft(2, '0')}-${wall.day.toString().padLeft(2, '0')}',
          ),
          onPressed: () async {
            final first = DateTime(today.year, today.month, today.day);
            final initial = DateTime(wall.year, wall.month, wall.day);
            final picked = await showDatePicker(
              context: context,
              initialDate: initial.isBefore(first) ? first : initial,
              firstDate: first,
              lastDate: DateTime(today.year + 10, today.month, today.day),
            );
            if (picked != null && context.mounted) {
              onChanged(
                manilaInstant(
                  picked.year,
                  picked.month,
                  picked.day,
                  wall.hour,
                  wall.minute,
                ),
              );
            }
          },
        ),
        TextButton.icon(
          icon: const Icon(Icons.schedule),
          label: Text('Time: ${formatManilaDateTime(deadline)}'),
          onPressed: () async {
            final picked = await showTimePicker(
              context: context,
              initialTime: TimeOfDay(hour: wall.hour, minute: wall.minute),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(alwaysUse24HourFormat: false),
                child: child!,
              ),
            );
            if (picked != null && context.mounted) {
              onChanged(
                manilaInstant(
                  wall.year,
                  wall.month,
                  wall.day,
                  picked.hour,
                  picked.minute,
                ),
              );
            }
          },
        ),
      ],
    );
  }
}
