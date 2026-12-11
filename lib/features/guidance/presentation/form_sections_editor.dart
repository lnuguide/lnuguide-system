import 'package:flutter/material.dart';

import '../../../core/live/assessment_draft_repository.dart';

int _idCounter = 0;
String _newId(String prefix) =>
    '$prefix${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${(_idCounter++).toRadixString(36)}';

bool _hasChoices(AssessmentQuestionType type) =>
    type == AssessmentQuestionType.multipleChoice ||
    type == AssessmentQuestionType.checkboxes ||
    type == AssessmentQuestionType.dropdown;

List<String> _choiceLabels(String raw) => [
  for (final line in raw.split('\n'))
    if (line.trim().isNotEmpty) line.trim(),
];

String questionTypeLabel(AssessmentQuestionType type) => switch (type) {
  AssessmentQuestionType.multipleChoice => 'Multiple choice',
  AssessmentQuestionType.checkboxes => 'Checkboxes',
  AssessmentQuestionType.dropdown => 'Dropdown',
  AssessmentQuestionType.shortAnswer => 'Short answer',
  AssessmentQuestionType.paragraph => 'Paragraph',
  AssessmentQuestionType.linearScale => 'Rating scale (1–5)',
};

class QuestionEditorModel {
  QuestionEditorModel([AssessmentQuestionDraft? draft])
    : key = draft != null && draft.key.isNotEmpty ? draft.key : _newId('k'),
      prompt = TextEditingController(text: draft?.prompt ?? ''),
      choices = TextEditingController(text: draft?.choices ?? ''),
      type = draft?.type ?? AssessmentQuestionType.multipleChoice,
      required = draft?.required ?? false;

  final String key;
  final TextEditingController prompt;
  final TextEditingController choices;
  AssessmentQuestionType type;
  bool required;

  QuestionEditorModel copy() => QuestionEditorModel(
    AssessmentQuestionDraft(
      prompt: prompt.text,
      type: type,
      required: required,
      choices: choices.text,
    ),
  );

  AssessmentQuestionDraft toDraft(String sectionId) => AssessmentQuestionDraft(
    prompt: prompt.text.trim(),
    choices: choices.text.trim(),
    type: type,
    required: required,
    key: key,
    sectionId: sectionId,
  );

  void dispose() {
    prompt.dispose();
    choices.dispose();
  }
}

class BranchEditorModel {
  BranchEditorModel({this.questionKey, this.choice, this.target = 'submit'});
  String? questionKey;
  String? choice;
  String target;
}

class SectionEditorModel {
  SectionEditorModel({
    String? id,
    String title = '',
    String description = '',
    List<QuestionEditorModel>? questions,
    List<BranchEditorModel>? branches,
  }) : id = id ?? _newId('s'),
       title = TextEditingController(text: title),
       description = TextEditingController(text: description),
       questions = questions ?? [],
       branches = branches ?? [];

  final String id;
  final TextEditingController title;
  final TextEditingController description;
  final List<QuestionEditorModel> questions;
  final List<BranchEditorModel> branches;

  void dispose() {
    title.dispose();
    description.dispose();
    for (final question in questions) {
      question.dispose();
    }
  }
}

/// Holds the sections, questions and branching rules being edited. Both the
/// assessment and teacher evaluation editors use it so they behave identically.
class FormSectionsController extends ChangeNotifier {
  FormSectionsController({
    List<AssessmentQuestionDraft> questions = const [],
    List<FormSectionDraft> sections = const [],
  }) {
    if (sections.isEmpty) {
      this.sections.add(
        SectionEditorModel(
          title: 'Section 1',
          questions: [for (final q in questions) QuestionEditorModel(q)],
        ),
      );
      return;
    }
    for (final section in sections) {
      this.sections.add(
        SectionEditorModel(
          id: section.id,
          title: section.title,
          description: section.description,
          questions: [
            for (final q in questions)
              if (q.sectionId == section.id ||
                  (q.sectionId.isEmpty && section == sections.first))
                QuestionEditorModel(q),
          ],
        ),
      );
    }
    for (var i = 0; i < sections.length; i++) {
      for (final branch in sections[i].branches) {
        final choice = branch.choice;
        this.sections[i].branches.add(
          BranchEditorModel(
            questionKey: branch.questionKey,
            choice: choice,
            target: branch.target,
          ),
        );
      }
    }
  }

  static const maxQuestions = 100;
  static const maxSections = 50;

  final sections = <SectionEditorModel>[];
  final _removed = <SectionEditorModel>[];

  int get questionCount =>
      sections.fold(0, (sum, section) => sum + section.questions.length);

  void changed() => notifyListeners();

  void addSection() {
    if (sections.length >= maxSections) return;
    sections.add(SectionEditorModel(title: 'Section ${sections.length + 1}'));
    notifyListeners();
  }

  void duplicateSection(int index) {
    if (sections.length >= maxSections) return;
    final source = sections[index];
    if (questionCount + source.questions.length > maxQuestions) return;
    final keyMap = <String, String>{};
    final copies = <QuestionEditorModel>[];
    for (final question in source.questions) {
      final copy = question.copy();
      keyMap[question.key] = copy.key;
      copies.add(copy);
    }
    sections.insert(
      index + 1,
      SectionEditorModel(
        title: '${source.title.text} (Copy)',
        description: source.description.text,
        questions: copies,
        branches: [
          for (final branch in source.branches)
            BranchEditorModel(
              questionKey: keyMap[branch.questionKey],
              choice: branch.choice,
              target: branch.target,
            ),
        ],
      ),
    );
    notifyListeners();
  }

  void removeSection(int index) {
    if (sections.length <= 1) return;
    _removed.add(sections.removeAt(index));
    notifyListeners();
  }

  void moveSection(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= sections.length) return;
    sections.insert(target, sections.removeAt(index));
    notifyListeners();
  }

  void addQuestion(SectionEditorModel section) {
    if (questionCount >= maxQuestions) return;
    section.questions.add(QuestionEditorModel());
    notifyListeners();
  }

  void removeQuestion(SectionEditorModel section, int index) {
    _removedQuestions.add(section.questions.removeAt(index));
    notifyListeners();
  }

  final _removedQuestions = <QuestionEditorModel>[];

  void moveQuestion(SectionEditorModel section, int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= section.questions.length) return;
    section.questions.insert(target, section.questions.removeAt(index));
    notifyListeners();
  }

  /// Questions in section order; ids tie each question to its section.
  List<AssessmentQuestionDraft> toQuestions() => [
    for (final section in sections)
      for (final question in section.questions) question.toDraft(section.id),
  ];

  /// Branching rules that no longer point at a real question, choice or later
  /// section are dropped, so a saved draft never contains a broken rule.
  List<FormSectionDraft> toSections() {
    final result = <FormSectionDraft>[];
    for (var i = 0; i < sections.length; i++) {
      final section = sections[i];
      final laterIds = {for (final s in sections.skip(i + 1)) s.id};
      final branches = <FormBranchDraft>[];
      for (final branch in section.branches) {
        final question = section.questions
            .where((q) => q.key == branch.questionKey && _hasChoices(q.type))
            .firstOrNull;
        if (question == null ||
            branch.choice == null ||
            !_choiceLabels(question.choices.text).contains(branch.choice)) {
          continue;
        }
        if (branch.target != 'submit' && !laterIds.contains(branch.target)) {
          continue;
        }
        branches.add(
          FormBranchDraft(
            questionKey: question.key,
            choice: branch.choice!,
            target: branch.target,
          ),
        );
      }
      result.add(
        FormSectionDraft(
          id: section.id,
          title: section.title.text.trim(),
          description: section.description.text.trim(),
          branches: branches,
        ),
      );
    }
    return result;
  }

  /// Returns a message when the form cannot be saved as-is.
  String? validate() {
    for (var i = 0; i < sections.length; i++) {
      if (sections[i].questions.isEmpty && sections.length > 1) {
        return 'Section ${i + 1} has no questions. Add one or delete the section.';
      }
    }
    return null;
  }

  @override
  void dispose() {
    for (final section in [...sections, ..._removed]) {
      section.dispose();
    }
    for (final question in _removedQuestions) {
      question.dispose();
    }
    super.dispose();
  }
}

class FormSectionsEditor extends StatelessWidget {
  const FormSectionsEditor({super.key, required this.controller});
  final FormSectionsController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Sections and questions',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              '${controller.sections.length} sections · ${controller.questionCount} questions',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < controller.sections.length; i++)
          _SectionCard(
            key: ObjectKey(controller.sections[i]),
            controller: controller,
            index: i,
          ),
        OutlinedButton.icon(
          onPressed: controller.sections.length >= FormSectionsController.maxSections
              ? null
              : controller.addSection,
          icon: const Icon(Icons.add),
          label: const Text('Add section'),
        ),
      ],
    ),
  );
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({super.key, required this.controller, required this.index});
  final FormSectionsController controller;
  final int index;

  SectionEditorModel get section => controller.sections[index];

  Future<void> _delete(BuildContext context) async {
    if (section.questions.isNotEmpty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Delete section?'),
          content: Text(
            'This removes the section and its ${section.questions.length} question(s) from the draft. Changes are saved only when you save the draft.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    controller.removeSection(index);
  }

  @override
  Widget build(BuildContext context) {
    final count = controller.sections.length;
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [
                Text(
                  'Section ${index + 1} of $count',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                IconButton(
                  tooltip: 'Move section up',
                  onPressed: index == 0
                      ? null
                      : () => controller.moveSection(index, -1),
                  icon: const Icon(Icons.arrow_upward),
                ),
                IconButton(
                  tooltip: 'Move section down',
                  onPressed: index == count - 1
                      ? null
                      : () => controller.moveSection(index, 1),
                  icon: const Icon(Icons.arrow_downward),
                ),
                IconButton(
                  tooltip: 'Duplicate section',
                  onPressed: () => controller.duplicateSection(index),
                  icon: const Icon(Icons.copy_outlined),
                ),
                IconButton(
                  tooltip: 'Delete section',
                  onPressed: count <= 1 ? null : () => _delete(context),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            TextFormField(
              controller: section.title,
              maxLength: 150,
              decoration: const InputDecoration(labelText: 'Section title'),
            ),
            TextFormField(
              controller: section.description,
              maxLength: 4000,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Section description (optional)',
              ),
            ),
            const SizedBox(height: 8),
            if (section.questions.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('No questions in this section yet.'),
              ),
            for (var q = 0; q < section.questions.length; q++)
              _QuestionCard(
                key: ObjectKey(section.questions[q]),
                question: section.questions[q],
                index: q,
                onChanged: controller.changed,
                onRemove: () => controller.removeQuestion(section, q),
                onUp: q == 0 ? null : () => controller.moveQuestion(section, q, -1),
                onDown: q == section.questions.length - 1
                    ? null
                    : () => controller.moveQuestion(section, q, 1),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: controller.questionCount >= FormSectionsController.maxQuestions
                    ? null
                    : () => controller.addQuestion(section),
                icon: const Icon(Icons.add),
                label: const Text('Add question'),
              ),
            ),
            const SizedBox(height: 8),
            _BranchingPanel(controller: controller, index: index),
          ],
        ),
      ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    super.key,
    required this.question,
    required this.index,
    required this.onChanged,
    required this.onRemove,
    required this.onUp,
    required this.onDown,
  });
  final QuestionEditorModel question;
  final int index;
  final VoidCallback onChanged;
  final VoidCallback onRemove;
  final VoidCallback? onUp;
  final VoidCallback? onDown;

  @override
  Widget build(BuildContext context) => Card(
    elevation: 0,
    color: Theme.of(context).colorScheme.surfaceContainerLowest,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: Theme.of(context).dividerColor),
    ),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Question ${index + 1}')),
              IconButton(
                tooltip: 'Move question up',
                onPressed: onUp,
                icon: const Icon(Icons.arrow_upward),
              ),
              IconButton(
                tooltip: 'Move question down',
                onPressed: onDown,
                icon: const Icon(Icons.arrow_downward),
              ),
              IconButton(
                tooltip: 'Remove question',
                onPressed: onRemove,
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
          TextFormField(
            controller: question.prompt,
            maxLength: 1000,
            decoration: const InputDecoration(labelText: 'Question'),
          ),
          DropdownButtonFormField<AssessmentQuestionType>(
            initialValue: question.type,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Question type'),
            items: [
              for (final type in AssessmentQuestionType.values)
                DropdownMenuItem(
                  value: type,
                  child: Text(questionTypeLabel(type)),
                ),
            ],
            onChanged: (type) {
              if (type != null) {
                question.type = type;
                onChanged();
              }
            },
          ),
          if (_hasChoices(question.type))
            TextFormField(
              controller: question.choices,
              maxLength: 12000,
              minLines: 2,
              maxLines: 6,
              onChanged: (_) => onChanged(),
              decoration: const InputDecoration(
                labelText: 'Choices',
                helperText: 'Enter one choice per line.',
              ),
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Required'),
            value: question.required,
            onChanged: (value) {
              question.required = value;
              onChanged();
            },
          ),
        ],
      ),
    ),
  );
}

class _BranchingPanel extends StatelessWidget {
  const _BranchingPanel({required this.controller, required this.index});
  final FormSectionsController controller;
  final int index;

  @override
  Widget build(BuildContext context) {
    final section = controller.sections[index];
    final choiceQuestions = [
      for (final q in section.questions)
        if (_hasChoices(q.type) && _choiceLabels(q.choices.text).length >= 2) q,
    ];
    final later = controller.sections.skip(index + 1).toList();
    String label(SectionEditorModel s) {
      final title = s.title.text.trim();
      final position = controller.sections.indexOf(s) + 1;
      return title.isEmpty ? 'Section $position' : 'Section $position: $title';
    }

    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text('Conditional branching (${section.branches.length})'),
      subtitle: const Text(
        'Skip ahead based on an answer in this section.',
      ),
      children: [
        if (choiceQuestions.isEmpty)
          const Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Add a multiple choice, checkbox or dropdown question with at least two choices to create a rule.',
              ),
            ),
          ),
        for (var b = 0; b < section.branches.length; b++)
          _BranchRow(
            key: ObjectKey(section.branches[b]),
            branch: section.branches[b],
            questions: choiceQuestions,
            targets: [
              for (final s in later) (id: s.id, label: label(s)),
            ],
            onChanged: controller.changed,
            onRemove: () {
              section.branches.removeAt(b);
              controller.changed();
            },
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: choiceQuestions.isEmpty || section.branches.length >= 20
                ? null
                : () {
                    section.branches.add(BranchEditorModel());
                    controller.changed();
                  },
            icon: const Icon(Icons.call_split),
            label: const Text('Add branching rule'),
          ),
        ),
      ],
    );
  }
}

class _BranchRow extends StatelessWidget {
  const _BranchRow({
    super.key,
    required this.branch,
    required this.questions,
    required this.targets,
    required this.onChanged,
    required this.onRemove,
  });
  final BranchEditorModel branch;
  final List<QuestionEditorModel> questions;
  final List<({String id, String label})> targets;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final question = questions.where((q) => q.key == branch.questionKey).firstOrNull;
    final choices = question == null ? <String>[] : _choiceLabels(question.choices.text);
    final choice = choices.contains(branch.choice) ? branch.choice : null;
    final target = branch.target == 'submit' ||
            targets.any((t) => t.id == branch.target)
        ? branch.target
        : 'submit';
    Widget field<T>(
      String label,
      T? value,
      List<DropdownMenuItem<T>> items,
      ValueChanged<T?> onChanged,
    ) => DropdownButtonFormField<T>(
      key: ValueKey('$label-$value-${items.length}'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: items,
      onChanged: onChanged,
    );
    final fields = [
      field<String>(
        'If question',
        question?.key,
        [
          for (final q in questions)
            DropdownMenuItem(
              value: q.key,
              child: Text(
                q.prompt.text.trim().isEmpty ? 'Untitled question' : q.prompt.text.trim(),
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        (value) {
          branch.questionKey = value;
          branch.choice = null;
          onChanged();
        },
      ),
      field<String>(
        'Is answered',
        choice,
        [
          for (final c in choices)
            DropdownMenuItem(value: c, child: Text(c, overflow: TextOverflow.ellipsis)),
        ],
        (value) {
          branch.choice = value;
          onChanged();
        },
      ),
      field<String>(
        'Go to',
        target,
        [
          const DropdownMenuItem(
            value: 'submit',
            child: Text('Review and submit'),
          ),
          for (final t in targets)
            DropdownMenuItem(
              value: t.id,
              child: Text(t.label, overflow: TextOverflow.ellipsis),
            ),
        ],
        (value) {
          branch.target = value ?? 'submit';
          onChanged();
        },
      ),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 640;
          final remove = IconButton(
            tooltip: 'Remove rule',
            onPressed: onRemove,
            icon: const Icon(Icons.close),
          );
          if (wide) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final f in fields) ...[Expanded(child: f), const SizedBox(width: 8)],
                remove,
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final f in fields) ...[f, const SizedBox(height: 8)],
              Align(alignment: Alignment.centerRight, child: remove),
            ],
          );
        },
      ),
    );
  }
}
