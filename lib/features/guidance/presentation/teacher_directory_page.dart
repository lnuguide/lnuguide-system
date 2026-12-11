import 'package:flutter/material.dart';

import '../../../core/live/live_session.dart';
import '../../../core/live/teacher_directory_repository.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import 'web/students_table.dart';

class TeacherDirectoryPage extends StatefulWidget {
  const TeacherDirectoryPage({super.key, this.embedded = false});
  final bool embedded;
  @override
  State<TeacherDirectoryPage> createState() => _TeacherDirectoryPageState();
}

class _TeacherDirectoryPageState extends State<TeacherDirectoryPage> {
  final _search = TextEditingController();
  final _tableScroll = ScrollController();
  late final _teachers = TeacherDirectoryRepository.instance.watch();
  int _page = 0;
  int _pageSize = 5;

  Widget _actions(DirectoryTeacher teacher) => PopupMenuButton<String>(
    tooltip: 'Teacher actions',
    icon: const Icon(Icons.more_vert),
    position: PopupMenuPosition.under,
    offset: const Offset(0, 4),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    elevation: 4,
    onSelected: (action) {
      switch (action) {
        case 'details':
          _details(teacher);
        case 'edit':
          _edit(teacher);
        case 'delete':
          _delete(teacher);
      }
    },
    itemBuilder: (context) => [
      const PopupMenuItem(
        value: 'details',
        child: ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.visibility_outlined),
          title: Text('View Details'),
        ),
      ),
      const PopupMenuItem(
        value: 'edit',
        child: ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.edit_outlined),
          title: Text('Edit'),
        ),
      ),
      PopupMenuItem(
        value: 'delete',
        child: ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            Icons.delete_outline,
            color: Theme.of(context).colorScheme.error,
          ),
          title: Text(
            'Delete',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      ),
    ],
  );

  @override
  void dispose() {
    _search.dispose();
    _tableScroll.dispose();
    super.dispose();
  }

  Future<void> _edit([DirectoryTeacher? teacher]) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => _TeacherEditor(teacher: teacher)),
    );
  }

  Future<void> _delete(DirectoryTeacher teacher) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete teacher?'),
        content: Text(
          'Remove ${teacher.name} from the directory? Existing evaluations and responses will be retained.',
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
    if (confirmed != true || !mounted) return;
    try {
      await TeacherDirectoryRepository.instance.delete(teacher.code);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Teacher removed from the directory.')),
        );
      }
    } catch (error) {
      debugPrint('Could not delete teacher: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not delete teacher. Please try again.'),
          ),
        );
      }
    }
  }

  void _details(DirectoryTeacher teacher) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(teacher.name),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Teacher code/ID: ${teacher.code}'),
            Text('Department: ${teacher.department}'),
            const SizedBox(height: 12),
            const Text(
              'Subjects',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            for (final entry in teacher.subjects.entries)
              Text('${entry.key} · ${entry.value}'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.embedded) ...[
          Text(
            'Teacher Directory',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          const Text('Search and manage teachers and their subjects.'),
          const SizedBox(height: 16),
        ],
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: 340,
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() => _page = 0),
                decoration: InputDecoration(
                  labelText: 'Search teachers',
                  hintText: 'Name, ID, subject, or department',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () => setState(() {
                            _search.clear();
                            _page = 0;
                          }),
                          icon: const Icon(Icons.clear),
                        ),
                ),
              ),
            ),
            FilledButton.icon(
              onPressed: () => _edit(),
              icon: const Icon(Icons.add),
              label: const Text('Add Teacher'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        StreamBuilder<List<DirectoryTeacher>>(
          stream: _teachers,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const LnuCard(
                child: Text(
                  'Could not load teachers. Reopen this page to retry.',
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final query = _search.text.trim().toLowerCase();
            final teachers = snapshot.requireData
                .where(
                  (t) => [
                    t.name,
                    t.code,
                    t.department,
                    ...t.subjects.keys,
                    ...t.subjects.values,
                  ].any((field) => field.toLowerCase().contains(query)),
                )
                .toList();
            if (teachers.isEmpty) {
              return LnuCard(
                child: Text(
                  query.isEmpty
                      ? 'No teachers added yet.'
                      : 'No teachers match your search.',
                ),
              );
            }
            final pageCount = (teachers.length / _pageSize).ceil();
            final page = _page.clamp(0, pageCount - 1);
            final start = page * _pageSize;
            final end = (start + _pageSize).clamp(0, teachers.length);
            final visible = teachers.sublist(start, end);
            Widget pagination() => DirectoryPaginationBar(
              total: teachers.length,
              start: start,
              end: end,
              page: page,
              pageCount: pageCount,
              pageSize: _pageSize,
              pageSizes: const [3, 5, 10],
              onPage: (value) => setState(() => _page = value),
              onPageSize: (value) => setState(() {
                _pageSize = value;
                _page = 0;
              }),
            );
            return Column(
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final palette = context.palette;
                    return DecoratedBox(
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: palette.border),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Column(
                          children: [
                            Scrollbar(
                              controller: _tableScroll,
                              thumbVisibility: true,
                              child: SingleChildScrollView(
                                controller: _tableScroll,
                                scrollDirection: Axis.horizontal,
                                child: SizedBox(
                                  width: constraints.maxWidth < 1500
                                      ? 1500
                                      : constraints.maxWidth,
                                  child: Column(
                                    children: [
                                      Container(
                                        height: 46,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                        ),
                                        decoration: BoxDecoration(
                                          color: palette.background,
                                          border: Border(
                                            bottom: BorderSide(
                                              color: palette.border,
                                            ),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            for (final (label, flex) in [
                                              ('Teacher Name', 25),
                                              ('Teacher Code/ID', 16),
                                              ('Subjects and Codes', 31),
                                              ('Department', 21),
                                              ('Actions', 20),
                                            ])
                                              Expanded(
                                                flex: flex,
                                                child: Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        right: 16,
                                                      ),
                                                  child: Text(
                                                    label,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .labelMedium
                                                        ?.copyWith(
                                                          color: palette.muted,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      for (final teacher in visible)
                                        InkWell(
                                          onTap: () => _details(teacher),
                                          child: Container(
                                            constraints: const BoxConstraints(
                                              minHeight: 76,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 16,
                                              vertical: 14,
                                            ),
                                            decoration: BoxDecoration(
                                              border: Border(
                                                bottom: BorderSide(
                                                  color: palette.border,
                                                ),
                                              ),
                                            ),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  flex: 25,
                                                  child: Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                          right: 16,
                                                        ),
                                                    child: Text(
                                                      teacher.name,
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                Expanded(
                                                  flex: 16,
                                                  child: Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                          right: 16,
                                                        ),
                                                    child: Text(teacher.code),
                                                  ),
                                                ),
                                                Expanded(
                                                  flex: 31,
                                                  child: Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                          right: 16,
                                                        ),
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        for (final subject
                                                            in teacher
                                                                .subjects
                                                                .entries)
                                                          Text(
                                                            '${subject.key} · ${subject.value}',
                                                          ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                                Expanded(
                                                  flex: 21,
                                                  child: Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                          right: 16,
                                                        ),
                                                    child: Text(
                                                      teacher.department,
                                                    ),
                                                  ),
                                                ),
                                                Expanded(
                                                  flex: 20,
                                                  child: Row(
                                                    children: [
                                                      _actions(teacher),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            pagination(),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            );
          },
        ),
      ],
    );
    if (widget.embedded) return content;
    return Scaffold(
      appBar: AppBar(title: const Text('Teacher Directory')),
      body: LnuPageLayout(maxWidth: 1400, child: content),
    );
  }
}

class _SubjectFields {
  _SubjectFields([String code = '', String name = ''])
    : code = TextEditingController(text: code),
      name = TextEditingController(text: name);
  final TextEditingController code;
  final TextEditingController name;
  void dispose() {
    code.dispose();
    name.dispose();
  }
}

class _TeacherEditor extends StatefulWidget {
  const _TeacherEditor({this.teacher});
  final DirectoryTeacher? teacher;
  @override
  State<_TeacherEditor> createState() => _TeacherEditorState();
}

class _TeacherEditorState extends State<_TeacherEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.teacher?.name ?? '');
  late final _code = TextEditingController(text: widget.teacher?.code ?? '');
  late final _department = TextEditingController(
    text: widget.teacher?.department ?? '',
  );
  late final _subjects = widget.teacher == null
      ? <_SubjectFields>[_SubjectFields()]
      : [
          for (final entry in widget.teacher!.subjects.entries)
            _SubjectFields(entry.key, entry.value),
        ];
  final _removed = <_SubjectFields>[];
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _department.dispose();
    for (final subject in [..._subjects, ..._removed]) {
      subject.dispose();
    }
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'This field is required.' : null;
  String? _id(String? value) =>
      !RegExp(r'^[A-Za-z0-9_-]{1,50}$').hasMatch(value?.trim() ?? '')
      ? 'Use 1–50 letters, numbers, hyphens or underscores.'
      : null;

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    if (LiveSession.user?.isGuidance != true) {
      setState(
        () => _error = 'Your Guidance session has ended. Sign in again.',
      );
      return;
    }
    final subjects = <String, String>{};
    for (final subject in _subjects) {
      final code = subject.code.text.trim().toUpperCase();
      if (subjects.containsKey(code)) {
        setState(() => _error = 'Each subject code must be unique.');
        return;
      }
      subjects[code] = subject.name.text.trim();
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await TeacherDirectoryRepository.instance.save(
        DirectoryTeacher(
          code: _code.text.trim().toUpperCase(),
          name: _name.text.trim(),
          department: _department.text.trim(),
          subjects: subjects,
        ),
        creating: widget.teacher == null,
      );
      if (mounted) Navigator.pop(context);
    } on TeacherAlreadyExists {
      if (mounted) {
        setState(
          () => _error = 'This teacher code is already in use or reserved.',
        );
      }
    } catch (error) {
      debugPrint('Could not save teacher: $error');
      if (mounted) {
        setState(
          () => _error =
              'Could not save teacher. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.teacher == null ? 'Add Teacher' : 'Edit Teacher'),
    ),
    body: LnuPageLayout(
      maxWidth: 720,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _name,
              maxLength: 150,
              decoration: const InputDecoration(labelText: 'Teacher Name'),
              validator: _required,
            ),
            TextFormField(
              controller: _code,
              enabled: widget.teacher == null,
              maxLength: 50,
              decoration: const InputDecoration(labelText: 'Teacher Code/ID'),
              validator: _id,
            ),
            TextFormField(
              controller: _department,
              maxLength: 150,
              decoration: const InputDecoration(labelText: 'Department'),
              validator: _required,
            ),
            Text('Subjects', style: Theme.of(context).textTheme.titleLarge),
            for (final subject in _subjects)
              LnuCard(
                child: Column(
                  children: [
                    TextFormField(
                      controller: subject.name,
                      maxLength: 150,
                      decoration: const InputDecoration(labelText: 'Subject'),
                      validator: _required,
                    ),
                    TextFormField(
                      controller: subject.code,
                      maxLength: 50,
                      decoration: const InputDecoration(
                        labelText: 'Subject Code',
                      ),
                      validator: _id,
                    ),
                    if (_subjects.length > 1)
                      TextButton.icon(
                        onPressed: () => setState(
                          () => _removed.add(
                            _subjects.removeAt(_subjects.indexOf(subject)),
                          ),
                        ),
                        icon: const Icon(Icons.remove_circle_outline),
                        label: const Text('Remove subject'),
                      ),
                  ],
                ),
              ),
            TextButton.icon(
              onPressed: _subjects.length >= 50
                  ? null
                  : () => setState(() => _subjects.add(_SubjectFields())),
              icon: const Icon(Icons.add),
              label: const Text('Add subject'),
            ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving...' : 'Save Teacher'),
            ),
          ],
        ),
      ),
    ),
  );
}
