import 'package:flutter/material.dart';

class AssessmentEvaluationTabs extends StatelessWidget {
  const AssessmentEvaluationTabs({
    super.key,
    required this.showEvaluations,
    required this.onChanged,
  });

  final bool showEvaluations;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 12,
    runSpacing: 8,
    children: [
      for (final (label, icon, evaluation) in [
        ('Student Assessments', Icons.assignment_outlined, false),
        ('Teacher Evaluations', Icons.groups_outlined, true),
      ])
        Semantics(
          selected: showEvaluations == evaluation,
          child: showEvaluations == evaluation
              ? FilledButton.icon(
                  onPressed: () {},
                  icon: Icon(icon),
                  label: Text(label),
                )
              : OutlinedButton.icon(
                  onPressed: () => onChanged(evaluation),
                  icon: Icon(icon),
                  label: Text(label),
                ),
        ),
    ],
  );
}
