import 'package:flutter/material.dart';

import '../../../core/live/directory_forms_repository.dart';
import '../../../core/live/form_results_repository.dart';
import '../../../core/live/published_form_repository.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import '../../../shared/widgets/lnu_section_header.dart';
import 'live_form_results_page.dart';

class StudentDirectoryResponses extends StatefulWidget {
  const StudentDirectoryResponses({super.key, required this.studentUid});
  final String? studentUid;

  @override
  State<StudentDirectoryResponses> createState() =>
      _StudentDirectoryResponsesState();
}

class _StudentDirectoryResponsesState extends State<StudentDirectoryResponses> {
  late final _forms = DirectoryFormsRepository.instance.watchForms();

  @override
  Widget build(BuildContext context) {
    final uid = widget.studentUid;
    if (uid == null || uid.isEmpty) {
      return const Text(
        'Student account identifier unavailable. Responses cannot be loaded.',
      );
    }
    return StreamBuilder<List<DirectoryForm>>(
      stream: _forms,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Text(
            'Could not load student responses. Reopen this profile to retry.',
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snapshot.requireData;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final kind in PublishedFormKind.values) ...[
              LnuSectionHeader(
                title: kind == PublishedFormKind.assessment
                    ? 'Assessment Responses'
                    : 'Teacher Evaluation Responses',
                description: 'Submitted answers are read-only and linked to this student account.',
              ),
              const SizedBox(height: 12),
              if (!docs.any((doc) => doc.kind == kind))
                const Text('No forms available.')
              else
                for (final doc in docs.where((doc) => doc.kind == kind))
                  _FormVersions(
                    key: ValueKey('${doc.id}-$uid'),
                    formId: doc.id,
                    kind: kind,
                    uid: uid,
                  ),
              const SizedBox(height: 20),
            ],
          ],
        );
      },
    );
  }
}

class _FormVersions extends StatefulWidget {
  const _FormVersions({
    super.key,
    required this.formId,
    required this.kind,
    required this.uid,
  });
  final String formId;
  final PublishedFormKind kind;
  final String uid;
  @override
  State<_FormVersions> createState() => _FormVersionsState();
}

class _FormVersionsState extends State<_FormVersions> {
  late final _versions = FormResultsRepository.instance.watchVersions(
    widget.formId,
    widget.kind,
  );
  @override
  Widget build(BuildContext context) => StreamBuilder<List<PublishedForm>>(
    stream: _versions,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Text('Could not load a form version.');
      }
      if (!snapshot.hasData) return const LinearProgressIndicator();
      return Column(
        children: [
          for (final form in snapshot.requireData)
            _StudentResponse(
              key: ValueKey('${form.id}-${form.version}-${widget.uid}'),
              form: form,
              uid: widget.uid,
            ),
        ],
      );
    },
  );
}

class _StudentResponse extends StatefulWidget {
  const _StudentResponse({super.key, required this.form, required this.uid});
  final PublishedForm form;
  final String uid;
  @override
  State<_StudentResponse> createState() => _StudentResponseState();
}

class _StudentResponseState extends State<_StudentResponse> {
  late final _response = PublishedFormRepository.instance.watchOwnResponse(
    formId: widget.form.id,
    version: widget.form.version,
    uid: widget.uid,
  );

  @override
  Widget build(BuildContext context) => StreamBuilder<SavedFormResponse?>(
    stream: _response,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Text('Could not load a student response.');
      }
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const LinearProgressIndicator();
      }
      final response = snapshot.data;
      if (response == null || !response.submitted) {
        return const SizedBox.shrink();
      }
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: LnuCard(
          padding: EdgeInsets.zero,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  _DirectoryResponsePage(form: widget.form, uid: widget.uid),
            ),
          ),
          child: ListTile(
            title: Text(widget.form.title),
            subtitle: Text('Version ${widget.form.version} · Submitted'),
            trailing: const Icon(Icons.chevron_right),
          ),
        ),
      );
    },
  );
}

class _DirectoryResponsePage extends StatefulWidget {
  const _DirectoryResponsePage({required this.form, required this.uid});
  final PublishedForm form;
  final String uid;
  @override
  State<_DirectoryResponsePage> createState() => _DirectoryResponsePageState();
}

class _DirectoryResponsePageState extends State<_DirectoryResponsePage> {
  late final _response = PublishedFormRepository.instance.watchOwnResponse(
    formId: widget.form.id,
    version: widget.form.version,
    uid: widget.uid,
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Student response')),
    body: StreamBuilder<SavedFormResponse?>(
      stream: _response,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Could not load this response.'));
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final response = snapshot.data;
        if (response == null || !response.submitted) {
          return const Center(
            child: Text('This submitted response is no longer available.'),
          );
        }
        final form = widget.form;
        return LnuPageLayout(
          maxWidth: 850,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                form.title,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Text('Version ${form.version} · Read-only'),
              const SizedBox(height: 16),
              for (var i = 0; i < form.questions.length; i++) ...[
                QuestionResponseCard(
                  index: i,
                  question: form.questions[i],
                  answer: response.answers[form.questions[i].id],
                ),
                const SizedBox(height: 12),
              ],
            ],
          ),
        );
      },
    ),
  );
}
