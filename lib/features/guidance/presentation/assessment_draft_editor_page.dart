import 'package:flutter/material.dart';

import 'form_sections_editor.dart';
import 'student_form_preview_page.dart';

import '../../../core/live/assessment_draft_repository.dart';
import '../../../core/live/live_session.dart';
import '../../../shared/widgets/lnu_page_layout.dart';


class AssessmentDraftEditorPage extends StatefulWidget {
  const AssessmentDraftEditorPage({super.key, this.draft});

  final AssessmentDraft? draft;

  @override
  State<AssessmentDraftEditorPage> createState() =>
      _AssessmentDraftEditorPageState();
}

class _AssessmentDraftEditorPageState extends State<AssessmentDraftEditorPage> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.draft?.title ?? '');
  late final _description = TextEditingController(
    text: widget.draft?.description ?? '',
  );
  late final _instructions = TextEditingController(
    text: widget.draft?.instructions ?? '',
  );
  late final _sections = FormSectionsController(
    questions: widget.draft?.questions ?? const [],
    sections: widget.draft?.sections ?? const [],
  );
  bool _saving = false;
  String? _error;

  AssessmentDraft _draft() => AssessmentDraft(
    id: widget.draft?.id ?? '',
    title: _title.text,
    description: _description.text,
    instructions: _instructions.text,
    categoryId: widget.draft?.categoryId ?? '',
    archived: widget.draft?.archived ?? false,
    questions: _sections.toQuestions(),
    sections: _sections.toSections(),
  );

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _instructions.dispose();
    _sections.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    final problem = _sections.validate();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final user = LiveSession.user;
    if (user == null || !user.isGuidance) {
      setState(
        () => _error = 'Your Guidance session has ended. Sign in again.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await AssessmentDraftRepository.instance.save(
        _draft(),
        authorEmail: user.email,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      debugPrint('Could not save assessment draft: $error');
      if (mounted) {
        setState(
          () => _error =
              'Could not save the draft. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  static String _label(AssessmentQuestionType type) => questionTypeLabel(type);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.draft == null
            ? 'Create assessment draft'
            : 'Edit assessment draft',
      ),
    ),
    body: LnuPageLayout(
      maxWidth: 850,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Save this private draft first. Publish and assign it from the management page. Scoring is not configured in this editor.',
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _title,
              maxLength: 150,
              decoration: const InputDecoration(labelText: 'Assessment title'),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter a title.'
                  : null,
            ),
            TextFormField(
              controller: _description,
              maxLength: 4000,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
            TextFormField(
              controller: _instructions,
              maxLength: 4000,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Instructions'),
            ),
            const SizedBox(height: 24),
            FormSectionsEditor(controller: _sections),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _saving
                  ? null
                  : () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            StudentFormPreviewPage.assessment(_draft()),
                      ),
                    ),
              icon: const Icon(Icons.visibility_outlined),
              label: const Text('Preview as Student'),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving...' : 'Save draft'),
            ),
          ],
        ),
      ),
    ),
  );
}

class AssessmentDraftPreviewPage extends StatelessWidget {
  const AssessmentDraftPreviewPage({super.key, required this.draft});

  final AssessmentDraft draft;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Assessment draft preview')),
    body: LnuPageLayout(
      maxWidth: 850,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            draft.title.trim().isEmpty ? 'Untitled assessment' : draft.title,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          if (draft.description.isNotEmpty) Text(draft.description),
          if (draft.instructions.isNotEmpty) Text(draft.instructions),
          const SizedBox(height: 12),
          const Text('Preview only. Answers cannot be entered or saved here.'),
          if (draft.questions.isEmpty) const Text('No questions added.'),
          for (var index = 0; index < draft.questions.length; index++)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${index + 1}. ${draft.questions[index].prompt.isEmpty ? 'Untitled question' : draft.questions[index].prompt}'
                      '${draft.questions[index].required ? ' *' : ''}',
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _AssessmentDraftEditorPageState._label(
                        draft.questions[index].type,
                      ),
                    ),
                    if (draft.questions[index].type ==
                            AssessmentQuestionType.multipleChoice ||
                        draft.questions[index].type ==
                            AssessmentQuestionType.checkboxes ||
                        draft.questions[index].type ==
                            AssessmentQuestionType.dropdown)
                      for (final choice in draft.questions[index].choices.split(
                        '\n',
                      ))
                        if (choice.trim().isNotEmpty)
                          Text('• ${choice.trim()}'),
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
