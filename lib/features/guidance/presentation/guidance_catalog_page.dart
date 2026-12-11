import 'package:flutter/material.dart';

import '../../../core/live/guidance_catalog_repository.dart';
import '../../../core/live/live_session.dart';
import '../../../shared/widgets/lnu_page_layout.dart';

class GuidanceCatalogPage extends StatefulWidget {
  const GuidanceCatalogPage({super.key, required this.teachers});

  final bool teachers;

  @override
  State<GuidanceCatalogPage> createState() => _GuidanceCatalogPageState();
}

class _GuidanceCatalogPageState extends State<GuidanceCatalogPage> {
  late final _repository = GuidanceCatalogRepository.instance;
  late final _teachers = _repository.watchTeachers();
  late final _categories = _repository.watchCategories();

  void _error(Object error) {
    debugPrint('Guidance catalog operation failed: $error');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Could not update records. Please try again.'),
      ),
    );
  }

  Future<void> _teacherEditor([TeacherAssignment? teacher]) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TeacherAssignmentEditorPage(teacher: teacher),
      ),
    );
  }

  Future<void> _categoryEditor([AssessmentCategory? category]) async {
    final value = await showDialog<String>(
      context: context,
      builder: (context) => _CategoryDialog(category: category),
    );
    if (value == null || !mounted) return;
    final user = LiveSession.user;
    if (user == null || !user.isGuidance) {
      _error(StateError('Guidance session ended.'));
      return;
    }
    try {
      await _repository.saveCategory(
        AssessmentCategory(
          id: category?.id ?? '',
          name: value,
          archived: category?.archived ?? false,
        ),
        authorEmail: user.email,
      );
    } catch (error) {
      _error(error);
    }
  }

  Future<void> _archiveTeacher(TeacherAssignment teacher) async {
    try {
      await _repository.archiveTeacher(teacher.id, !teacher.archived);
    } catch (error) {
      _error(error);
    }
  }

  Future<void> _archiveCategory(AssessmentCategory category) async {
    try {
      await _repository.archiveCategory(category.id, !category.archived);
    } catch (error) {
      _error(error);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.teachers ? 'Teacher assignments' : 'Assessment categories',
      ),
    ),
    body: LnuPageLayout(
      maxWidth: 850,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.teachers
                ? 'Create a teacher and subject assignment for each year level.'
                : 'Create the assessment categories used by Guidance Personnel.',
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: widget.teachers
                  ? () => _teacherEditor()
                  : () => _categoryEditor(),
              icon: const Icon(Icons.add),
              label: Text(
                widget.teachers ? 'Add teacher assignment' : 'Create category',
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (widget.teachers)
            StreamBuilder<List<TeacherAssignment>>(
              stream: _teachers,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Text('Could not load teacher assignments.');
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.requireData.isEmpty) {
                  return const Text('No teacher assignments yet.');
                }
                return Column(
                  children: [
                    for (final teacher in snapshot.requireData)
                      Card(
                        child: ListTile(
                          title: Text(teacher.teacherName),
                          subtitle: Text(
                            '${teacher.teacherCode} · ${teacher.subjectCode} · ${teacher.subjectName}\n'
                            '${teacher.collegeDepartment} · ${teacher.program} · Year ${teacher.assignedYearLevel}'
                            '${teacher.archived ? ' · Archived' : ''}',
                          ),
                          isThreeLine: true,
                          trailing: PopupMenuButton<String>(
                            tooltip: 'Teacher actions',
                            onSelected: (value) => value == 'edit'
                                ? _teacherEditor(teacher)
                                : _archiveTeacher(teacher),
                            itemBuilder: (_) => [
                              const PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit'),
                              ),
                              PopupMenuItem(
                                value: 'archive',
                                child: Text(
                                  teacher.archived ? 'Restore' : 'Archive',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            )
          else
            StreamBuilder<List<AssessmentCategory>>(
              stream: _categories,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Text('Could not load assessment categories.');
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.requireData.isEmpty) {
                  return const Text('No assessment categories yet.');
                }
                return Column(
                  children: [
                    for (final category in snapshot.requireData)
                      Card(
                        child: ListTile(
                          title: Text(category.name),
                          subtitle: category.archived
                              ? const Text('Archived')
                              : null,
                          trailing: PopupMenuButton<String>(
                            tooltip: 'Category actions',
                            onSelected: (value) => value == 'edit'
                                ? _categoryEditor(category)
                                : _archiveCategory(category),
                            itemBuilder: (_) => [
                              const PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit'),
                              ),
                              PopupMenuItem(
                                value: 'archive',
                                child: Text(
                                  category.archived ? 'Restore' : 'Archive',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    ),
  );
}

class _CategoryDialog extends StatefulWidget {
  const _CategoryDialog({this.category});

  final AssessmentCategory? category;

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  final _form = GlobalKey<FormState>();
  late final _controller = TextEditingController(
    text: widget.category?.name ?? '',
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.category == null ? 'Create category' : 'Edit category'),
    content: Form(
      key: _form,
      child: TextFormField(
        controller: _controller,
        autofocus: true,
        maxLength: 150,
        decoration: const InputDecoration(labelText: 'Category name'),
        validator: (value) => value == null || value.trim().isEmpty
            ? 'Enter a category name.'
            : null,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.pop(context, _controller.text.trim());
          }
        },
        child: const Text('Save'),
      ),
    ],
  );
}

class TeacherAssignmentEditorPage extends StatefulWidget {
  const TeacherAssignmentEditorPage({super.key, this.teacher});

  final TeacherAssignment? teacher;

  @override
  State<TeacherAssignmentEditorPage> createState() =>
      _TeacherAssignmentEditorPageState();
}

class _TeacherAssignmentEditorPageState
    extends State<TeacherAssignmentEditorPage> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(
    text: widget.teacher?.teacherName ?? '',
  );
  late final _code = TextEditingController(
    text: widget.teacher?.teacherCode ?? '',
  );
  late final _subject = TextEditingController(
    text: widget.teacher?.subjectName ?? '',
  );
  late final _subjectCode = TextEditingController(
    text: widget.teacher?.subjectCode ?? '',
  );
  late final _college = TextEditingController(
    text: widget.teacher?.collegeDepartment ?? '',
  );
  late final _program = TextEditingController(
    text: widget.teacher?.program ?? '',
  );
  late int? _year = widget.teacher?.assignedYearLevel;
  bool _saving = false;
  String? _errorMessage;

  @override
  void dispose() {
    for (final controller in [
      _name,
      _code,
      _subject,
      _subjectCode,
      _college,
      _program,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    final user = LiveSession.user;
    if (user == null || !user.isGuidance) {
      setState(
        () => _errorMessage = 'Your Guidance session has ended. Sign in again.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _errorMessage = null;
    });
    try {
      await GuidanceCatalogRepository.instance.saveTeacher(
        TeacherAssignment(
          id: widget.teacher?.id ?? '',
          teacherName: _name.text.trim(),
          teacherCode: _code.text.trim(),
          subjectName: _subject.text.trim(),
          subjectCode: _subjectCode.text.trim(),
          collegeDepartment: _college.text.trim(),
          program: _program.text.trim(),
          assignedYearLevel: _year!,
          archived: widget.teacher?.archived ?? false,
        ),
        authorEmail: user.email,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      debugPrint('Could not save teacher assignment: $error');
      if (mounted) {
        setState(
          () => _errorMessage =
              'Could not save the teacher assignment. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(String label, TextEditingController controller) =>
      TextFormField(
        controller: controller,
        maxLength: 150,
        decoration: InputDecoration(labelText: label),
        validator: (value) =>
            value == null || value.trim().isEmpty ? 'Enter $label.' : null,
      );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.teacher == null
            ? 'Add teacher assignment'
            : 'Edit teacher assignment',
      ),
    ),
    body: LnuPageLayout(
      maxWidth: 720,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _field('Teacher name', _name),
            _field('Teacher code/ID', _code),
            _field('Subject name', _subject),
            _field('Subject code', _subjectCode),
            _field('College/department', _college),
            _field('Program', _program),
            DropdownButtonFormField<int>(
              initialValue: _year,
              decoration: const InputDecoration(
                labelText: 'Assigned year level',
              ),
              items: [
                for (var year = 1; year <= 5; year++)
                  DropdownMenuItem(value: year, child: Text('Year $year')),
              ],
              onChanged: (value) => setState(() => _year = value),
              validator: (value) =>
                  value == null ? 'Select a year level.' : null,
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving...' : 'Save'),
            ),
          ],
        ),
      ),
    ),
  );
}
