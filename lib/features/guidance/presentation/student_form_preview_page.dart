import 'package:flutter/material.dart';

import '../../../core/live/assessment_draft_repository.dart';
import '../../../core/live/evaluation_draft_repository.dart';
import '../../../core/live/published_form_repository.dart';
import '../../student/presentation/student_form_wizard.dart';

class StudentFormPreviewPage extends StatelessWidget {
  const StudentFormPreviewPage.assessment(this.assessment, {super.key})
    : evaluation = null;
  const StudentFormPreviewPage.evaluation(this.evaluation, {super.key})
    : assessment = null;

  final AssessmentDraft? assessment;
  final EvaluationDraft? evaluation;

  @override
  Widget build(BuildContext context) {
    final drafts = assessment?.questions ?? evaluation!.questionDrafts;
    final draftSections = assessment?.sections ?? evaluation!.sections;
    String? idOf(String key) {
      final i = drafts.indexWhere((q) => q.key == key);
      return i < 0 ? null : 'q${i + 1}';
    }

    String? choiceOf(FormBranchDraft b) {
      final i = drafts.indexWhere((q) => q.key == b.questionKey);
      if (i < 0) return null;
      final labels = drafts[i].choices
          .split('\n')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      final c = labels.indexOf(b.choice);
      return c < 0 ? null : 'c${c + 1}';
    }

    final form = PublishedForm(
      id: 'preview',
      version: 1,
      kind: assessment != null
          ? PublishedFormKind.assessment
          : PublishedFormKind.evaluation,
      title: assessment?.title ?? evaluation!.title,
      description: assessment?.description ?? '',
      instructions: assessment?.instructions ?? '',
      eligibleYears: const [],
      startAt: DateTime.now(),
      deadlineAt: DateTime.now(),
      teacher: evaluation == null
          ? null
          : PublishedTeacher(
              teacherName: evaluation!.instructor,
              teacherCode: evaluation!.teacherCode,
              subjectName: evaluation!.subject,
              subjectCode: evaluation!.subjectCode,
              collegeDepartment: evaluation!.department,
            ),
      sections: [
        for (final s in draftSections)
          PublishedSection(
            id: s.id,
            title: s.title,
            description: s.description,
            branches: [
              for (final b in s.branches)
                if (idOf(b.questionKey) != null && choiceOf(b) != null)
                  PublishedBranch(
                    questionId: idOf(b.questionKey)!,
                    choiceId: choiceOf(b)!,
                    goTo: b.target,
                  ),
            ],
          ),
      ],
      questions: [
        for (var i = 0; i < drafts.length; i++)
          PublishedQuestion(
            id: 'q${i + 1}',
            sectionId: drafts[i].sectionId,
            prompt: drafts[i].prompt.isEmpty
                ? 'Untitled question'
                : drafts[i].prompt,
            type: PublishedQuestionType.values.byName(drafts[i].type.name),
            required: drafts[i].required,
            choices: [
              for (final (index, label)
                  in drafts[i].choices
                      .split('\n')
                      .map((s) => s.trim())
                      .where((s) => s.isNotEmpty)
                      .indexed)
                PublishedChoice(id: 'c${index + 1}', label: label),
            ],
            scaleMin: 1,
            scaleMax: 5,
          ),
      ],
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Preview as student')),
      body: drafts.isEmpty
          ? const Center(child: Text('Add a question to preview this form.'))
          : StudentFormWizard(form: form, preview: true),
    );
  }
}
