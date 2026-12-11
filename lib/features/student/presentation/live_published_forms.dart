import 'package:flutter/material.dart';

import 'dart:async';

import '../../../core/live/live_session.dart';
import '../../../core/live/philippine_time.dart';
import '../../../core/live/published_form_repository.dart';
import '../../../shared/widgets/lnu_shell_scope.dart';
import 'student_form_wizard.dart';

class LivePublishedForms extends StatefulWidget {
  const LivePublishedForms({
    super.key,
    required this.yearLevel,
    required this.department,
  });
  final int yearLevel;
  final String department;

  @override
  State<LivePublishedForms> createState() => _LivePublishedFormsState();
}

class _LivePublishedFormsState extends State<LivePublishedForms> {
  late final _repository = PublishedFormRepository.instance;
  late final _assessments = _repository.watchPublished(
    kind: PublishedFormKind.assessment,
    yearLevel: widget.yearLevel,
    department: widget.department,
  );
  late final _evaluations = _repository.watchPublished(
    kind: PublishedFormKind.evaluation,
    yearLevel: widget.yearLevel,
    department: widget.department,
  );

  Widget _section(String title, Stream<List<PublishedForm>> stream) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(title, style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      StreamBuilder<List<PublishedForm>>(
        stream: stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Text(
              'Could not load forms. Check your connection and reopen the dashboard.',
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final forms = snapshot.requireData;
          if (forms.isEmpty) {
            return const Text('No forms assigned to your year level.');
          }
          return Column(
            children: [
              for (final form in forms)
                _AssignedFormCard(
                  key: ValueKey('${form.id}-${form.version}'),
                  form: form,
                ),
            ],
          );
        },
      ),
      const SizedBox(height: 20),
    ],
  );

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _section('Assessments', _assessments),
      _section('Teacher evaluations', _evaluations),
    ],
  );
}

class _AssignedFormCard extends StatefulWidget {
  const _AssignedFormCard({super.key, required this.form});
  final PublishedForm form;
  @override
  State<_AssignedFormCard> createState() => _AssignedFormCardState();
}

class _AssignedFormCardState extends State<_AssignedFormCard> {
  Timer? _clock;
  @override
  void initState() {
    super.initState();
    _scheduleClock();
  }

  void _scheduleClock() {
    _clock?.cancel();
    final now = DateTime.now();
    final next = now.isBefore(widget.form.startAt)
        ? widget.form.startAt
        : widget.form.deadlineAt;
    if (now.isBefore(next)) {
      _clock = Timer(next.difference(now), () {
        if (mounted) setState(_scheduleClock);
      });
    }
  }

  @override
  void didUpdateWidget(covariant _AssignedFormCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _scheduleClock();
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  late final _response = PublishedFormRepository.instance.watchOwnResponse(
    formId: widget.form.id,
    version: widget.form.version,
    uid: LiveSession.user!.uid,
  );

  @override
  Widget build(BuildContext context) => StreamBuilder<SavedFormResponse?>(
    stream: _response,
    builder: (context, snapshot) {
      final form = widget.form;
      final submitted = snapshot.data?.submitted == true;
      final label = submitted
          ? 'View Submission'
          : snapshot.data != null
          ? 'Continue'
          : 'Start';
      final now = DateTime.now();
      final open =
          !now.isBefore(form.startAt) &&
          !formDeadlinePassed(form.deadlineAt, now);
      return Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(form.title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              if (form.teacher != null)
                Text(
                  '${form.teacher!.teacherName} · ${form.teacher!.subjectName}',
                ),
              Text(
                '${form.questions.length} questions · Deadline ${formatManilaDateTime(form.deadlineAt)}',
              ),
              const SizedBox(height: 8),
              Text(
                snapshot.hasError
                    ? 'Could not load your submission status.'
                    : snapshot.connectionState == ConnectionState.waiting
                    ? 'Loading status…'
                    : submitted
                    ? 'Submitted'
                    : formDeadlinePassed(form.deadlineAt, now)
                    ? 'Closed'
                    : snapshot.data != null
                    ? 'In progress'
                    : 'Not started',
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  onPressed:
                      snapshot.hasError ||
                          snapshot.connectionState == ConnectionState.waiting ||
                          (!submitted && !open)
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => LiveFormPage(form: form),
                          ),
                        ),
                  child: Text(
                    !submitted && !open
                        ? (formDeadlinePassed(form.deadlineAt, now)
                              ? 'Submission Closed – Deadline has passed'
                              : 'Not open yet')
                        : label,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class LiveFormPage extends StatefulWidget {
  const LiveFormPage({super.key, required this.form});
  final PublishedForm form;
  @override
  State<LiveFormPage> createState() => _LiveFormPageState();
}

class _LiveFormPageState extends State<LiveFormPage> {
  late final _form = PublishedFormRepository.instance.watchForm(widget.form.id);
  late final _response = PublishedFormRepository.instance.watchOwnResponse(
    formId: widget.form.id,
    version: widget.form.version,
    uid: LiveSession.user!.uid,
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    // Inside the phone shell the shell bar already carries the form title.
    appBar: LnuShellScope.hidesAppBar(context)
        ? null
        : AppBar(title: Text(widget.form.title)),
    body: StreamBuilder<SavedFormResponse?>(
      stream: _response,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text(
              'Could not load your response. Check your connection and reopen this form.',
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final saved = snapshot.data;
        return StreamBuilder<PublishedForm?>(
          stream: _form,
          builder: (context, publication) {
            final current = publication.data;
            final available =
                !publication.hasError &&
                publication.connectionState != ConnectionState.waiting &&
                current != null &&
                current.version == widget.form.version;
            return StudentFormWizard(
              form: available ? current : widget.form,
              saved: saved,
              available: available,
            );
          },
        );
      },
    ),
  );
}
