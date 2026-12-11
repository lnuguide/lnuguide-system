import 'package:flutter/material.dart';

import '../../../core/live/community_repository.dart';
import '../../../core/live/form_response_api.dart';
import '../../../core/live/form_results_repository.dart';
import '../../../core/live/live_session.dart';
import '../../../core/live/published_form_repository.dart';
import '../../../core/live/student_repository.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_page_layout.dart';

class LiveFormResultsPage extends StatefulWidget {
  const LiveFormResultsPage({
    super.key,
    required this.formId,
    required this.kind,
  });

  final String formId;
  final PublishedFormKind kind;

  @override
  State<LiveFormResultsPage> createState() => _LiveFormResultsPageState();
}

class _LiveFormResultsPageState extends State<LiveFormResultsPage> {
  late final _versions = FormResultsRepository.instance.watchVersions(
    widget.formId,
    widget.kind,
  );
  int? _selectedVersion;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Student submissions')),
    body: LnuPageLayout(
      maxWidth: 1050,
      child: StreamBuilder<List<PublishedForm>>(
        stream: _versions,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const _Notice(
              message:
                  'Could not load form versions. Reopen this page to retry.',
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final versions = snapshot.requireData;
          if (versions.isEmpty) {
            return const _Notice(message: 'No published versions.');
          }
          final selected =
              versions
                  .where((form) => form.version == _selectedVersion)
                  .firstOrNull ??
              versions.first;
          _selectedVersion = selected.version;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Responses',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: context.palette.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                selected.title,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Review individual student submissions. Responses are read-only.',
                style: TextStyle(color: context.palette.muted),
              ),
              const SizedBox(height: 20),
              LnuCard(
                child: Wrap(
                  spacing: 24,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Icon(Icons.history_rounded),
                    SizedBox(
                      width: 210,
                      child: DropdownButtonFormField<int>(
                        key: ValueKey('version-${selected.version}'),
                        initialValue: selected.version,
                        decoration: const InputDecoration(
                          labelText: 'Form version',
                        ),
                        items: [
                          for (final form in versions)
                            DropdownMenuItem(
                              value: form.version,
                              child: Text('Version ${form.version}'),
                            ),
                        ],
                        onChanged: (value) =>
                            setState(() => _selectedVersion = value),
                      ),
                    ),
                    Text(
                      '${selected.questions.length} questions',
                      style: TextStyle(color: context.palette.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _VersionResponses(
                key: ValueKey(selected.version),
                form: selected,
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _VersionResponses extends StatefulWidget {
  const _VersionResponses({super.key, required this.form});
  final PublishedForm form;

  @override
  State<_VersionResponses> createState() => _VersionResponsesState();
}

class _VersionResponsesState extends State<_VersionResponses> {
  late final _responses = FormResultsRepository.instance.watchSubmissions(
    widget.form.id,
    widget.form.version,
  );
  String? _studentUid;

  @override
  Widget build(BuildContext context) => StreamBuilder<List<FormSubmission>>(
    stream: _responses,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const _Notice(
          message: 'Could not load submissions. Reopen this page to retry.',
        );
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final submissions = snapshot.requireData;
      return ListenableBuilder(
        listenable: LiveSession.roster,
        builder: (context, _) {
          final index = submissions.indexWhere(
            (item) => item.studentUid == _studentUid,
          );
          final selected = index < 0 ? null : submissions[index];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LnuCard(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: context.palette.primary.withValues(alpha: .08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.people_outline_rounded,
                        color: context.palette.primary,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${submissions.length} ${submissions.length == 1 ? 'submission' : 'submissions'}',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            'Version ${widget.form.version} · submitted responses',
                            style: TextStyle(color: context.palette.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (submissions.isEmpty)
                const _Notice(
                  message: 'No submitted responses for this version.',
                )
              else if (selected == null) ...[
                Text(
                  'Individual responses',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  'Select a student to view their answers.',
                  style: TextStyle(color: context.palette.muted),
                ),
                const SizedBox(height: 12),
                for (final submission in submissions) ...[
                  _SubmissionTile(
                    submission: submission,
                    onTap: () =>
                        setState(() => _studentUid = submission.studentUid),
                  ),
                  const SizedBox(height: 10),
                ],
              ] else
                _IndividualResponse(
                  form: widget.form,
                  submission: selected,
                  index: index,
                  total: submissions.length,
                  onBack: () => setState(() => _studentUid = null),
                  onPrevious: index == 0
                      ? null
                      : () => setState(
                          () => _studentUid = submissions[index - 1].studentUid,
                        ),
                  onNext: index == submissions.length - 1
                      ? null
                      : () => setState(
                          () => _studentUid = submissions[index + 1].studentUid,
                        ),
                ),
            ],
          );
        },
      );
    },
  );
}

StudentRecord? _student(String uid) =>
    LiveSession.roster.value.where((record) => record.uid == uid).firstOrNull;

String _studentName(StudentRecord? student, String uid) =>
    student == null || student.fullName.trim().isEmpty
    ? 'Student account $uid'
    : student.fullName;

String _studentId(StudentRecord? student) =>
    student == null || student.studentId.trim().isEmpty
    ? 'Unavailable'
    : student.studentId;

String _date(DateTime? time) => time == null
    ? 'Submission date unavailable'
    : 'Submitted ${formatShortDateTime(time.toLocal())}';

class _SubmissionTile extends StatelessWidget {
  const _SubmissionTile({required this.submission, required this.onTap});
  final FormSubmission submission;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final student = _student(submission.studentUid);
    return LnuCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: context.palette.primary.withValues(alpha: .09),
          child: Icon(
            Icons.person_outline_rounded,
            color: context.palette.primary,
          ),
        ),
        title: Text(
          _studentName(student, submission.studentUid),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          'Student ID: ${_studentId(student)}\n${_date(submission.submittedAt)}',
        ),
        isThreeLine: true,
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}

class _IndividualResponse extends StatelessWidget {
  const _IndividualResponse({
    required this.form,
    required this.submission,
    required this.index,
    required this.total,
    required this.onBack,
    required this.onPrevious,
    required this.onNext,
  });
  final PublishedForm form;
  final FormSubmission submission;
  final int index;
  final int total;
  final VoidCallback onBack;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final student = _student(submission.studentUid);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton.icon(
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back_rounded),
              label: const Text('All submissions'),
            ),
            Wrap(
              spacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                IconButton(
                  tooltip: 'Previous submission',
                  onPressed: onPrevious,
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Text(
                  '${index + 1} of $total',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                IconButton(
                  tooltip: 'Next submission',
                  onPressed: onNext,
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        LnuCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Individual response',
                style: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(color: context.palette.primary),
              ),
              const SizedBox(height: 8),
              Text(
                _studentName(student, submission.studentUid),
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 5),
              Text('Student ID: ${_studentId(student)}'),
              const SizedBox(height: 4),
              Text(
                _date(submission.submittedAt),
                style: TextStyle(color: context.palette.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (var index = 0; index < form.questions.length; index++) ...[
          QuestionResponseCard(
            index: index,
            question: form.questions[index],
            answer: submission.response.answers[form.questions[index].id],
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class QuestionResponseCard extends StatelessWidget {
  const QuestionResponseCard({
    super.key,
    required this.index,
    required this.question,
    required this.answer,
  });
  final int index;
  final PublishedQuestion question;
  final FormResponseAnswer? answer;

  @override
  Widget build(BuildContext context) {
    final type = switch (question.type) {
      PublishedQuestionType.multipleChoice => 'Multiple choice',
      PublishedQuestionType.checkboxes => 'Checkboxes',
      PublishedQuestionType.dropdown => 'Dropdown',
      PublishedQuestionType.shortAnswer => 'Short answer',
      PublishedQuestionType.paragraph => 'Paragraph',
      PublishedQuestionType.linearScale => 'Rating scale',
    };
    final answer = this.answer;
    final answers = answer is ChoiceResponseAnswer
        ? answer.choiceIds
              .map(
                (id) =>
                    question.choices
                        .where((choice) => choice.id == id)
                        .firstOrNull
                        ?.label ??
                    'Unknown choice ($id)',
              )
              .toList()
        : answer is TextResponseAnswer
        ? [answer.text]
        : answer is ScaleResponseAnswer
        ? ['${answer.value}']
        : <String>[];
    return LnuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'QUESTION ${index + 1} · ${type.toUpperCase()}',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: context.palette.muted,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            question.prompt,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.palette.background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: answers.isEmpty
                ? Text(
                    'No answer',
                    style: TextStyle(color: context.palette.muted),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final value in answers)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (answer is ChoiceResponseAnswer) ...[
                                Icon(
                                  question.type ==
                                          PublishedQuestionType.checkboxes
                                      ? Icons.check_box_outlined
                                      : Icons.radio_button_checked,
                                  color: context.palette.primary,
                                  size: 19,
                                ),
                                const SizedBox(width: 10),
                              ],
                              Expanded(child: SelectableText(value)),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => LnuCard(child: Text(message));
}
