import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/live/live_session.dart';
import '../../../core/live/student_account_status.dart';
import '../../../core/live/student_repository.dart';
import '../../../core/live/student_status_admin.dart';
import '../../../core/theme/app_colors.dart';
import '../../../demo/guidance_dashboard_data.dart';
import '../../../demo/enrollment_verification_data.dart';
import '../../../demo/student_dashboard_data.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import '../../../shared/widgets/lnu_shell_scope.dart';
import 'enrollment_review_page.dart';
import 'guidance_page_banner.dart';
import 'student_profile_preview_page.dart';
import 'teacher_directory_page.dart';
import 'web/students_table.dart';

class StudentDirectoryPage extends StatefulWidget {
  const StudentDirectoryPage({super.key});

  @override
  State<StudentDirectoryPage> createState() => _StudentDirectoryPageState();
}

class _StudentDirectoryPageState extends State<StudentDirectoryPage> {
  final _searchController = TextEditingController();
  String _selectedYear = 'All years';
  String _selectedProgram = 'All programs';
  EnrollmentStatus? _selectedStatus;
  StudentAccountStatus? _selectedAccountStatus;
  int _page = 0;
  int _pageSize = 5;
  bool _showTeachers = false;
  bool _teacherVisited = false;
  bool _canManageStudentStatus = false;
  bool _changingStatus = false;
  bool _permissionsLoading = false;
  String? _permissionsError;

  static final _yearLevels = ['All years', ...DemoStudentProfile.yearLevels];

  @override
  void initState() {
    super.initState();
    if (LiveSession.isLive) _loadPermissions();
  }

  Future<void> _loadPermissions() async {
    setState(() {
      _canManageStudentStatus = false;
      _permissionsLoading = true;
      _permissionsError = null;
    });
    try {
      final allowed = await StudentStatusAdmin.instance
          .canManageStudentStatus();
      if (mounted) setState(() => _canManageStudentStatus = allowed);
    } on StudentStatusAdminException catch (error) {
      if (mounted) setState(() => _permissionsError = error.message);
    } on FirebaseAuthException {
      if (mounted) {
        setState(() => _permissionsError = 'Could not verify your session.');
      }
    } finally {
      if (mounted) setState(() => _permissionsLoading = false);
    }
  }

  Future<void> _changeStatus(DemoManagedStudent student) async {
    if (_changingStatus || !_canManageStudentStatus) return;
    setState(() => _changingStatus = true);
    try {
      await _runStatusChange(student);
    } finally {
      if (mounted) setState(() => _changingStatus = false);
    }
  }

  void _viewStatusHistory(DemoManagedStudent student) {
    if (!_canManageStudentStatus || student.uid == null) return;
    showDialog<void>(
      context: context,
      builder: (context) => _StatusHistoryDialog(student: student),
    );
  }

  Future<void> _runStatusChange(DemoManagedStudent student) async {
    final uid = student.uid;
    if (!_canManageStudentStatus || uid == null) return;
    final details =
        await showDialog<
          ({StudentAccountStatus status, String reason, String reference})
        >(
          context: context,
          builder: (context) =>
              _RestrictionDetailsDialog(name: student.fullName),
        );
    if (!mounted || details == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm restriction'),
        content: Text(
          'Set ${student.fullName} to ${details.status.label}? Their student access will be restricted and existing sessions will be revoked.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Restrict account'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    try {
      await StudentStatusAdmin.instance.restrict(
        studentUid: uid,
        status: details.status.name,
        reason: details.reason,
        verificationReference: details.reference,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Student status updated.')),
        );
      }
    } on StudentStatusAdminException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } on FirebaseAuthException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not verify your session.')),
        );
      }
    }
  }

  Widget _permissionNotice() {
    if (_permissionsLoading) {
      return const Text('Checking administrative permissions...');
    }
    if (_permissionsError == null) return const SizedBox.shrink();
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('Administrative actions unavailable: $_permissionsError'),
        TextButton(
          onPressed: _loadPermissions,
          child: const Text('Retry permissions'),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<DemoManagedStudent> get _source => LiveSession.isLive
      ? [for (final r in LiveSession.roster.value) LiveSession.asManaged(r)]
      : GuidanceDashboardDemoData.students;

  StudentAccountStatus? _accountStatus(DemoManagedStudent student) =>
      LiveSession.roster.value
          .where((record) => record.uid == student.uid)
          .firstOrNull
          ?.accountStatus;

  List<DemoManagedStudent> _filteredStudents({required bool web}) {
    final query = _searchController.text.trim().toLowerCase();
    return _source.where((student) {
      final matchesYear =
          _selectedYear == 'All years' || student.yearLevel == _selectedYear;
      final matchesSearch =
          query.isEmpty ||
          student.fullName.toLowerCase().contains(query) ||
          student.studentId.toLowerCase().contains(query) ||
          (web
              ? student.email.toLowerCase().contains(query)
              : student.program.toLowerCase().contains(query));
      final matchesAccount =
          _selectedAccountStatus == null ||
          _accountStatus(student) == _selectedAccountStatus;
      if (!web) return matchesYear && matchesSearch && matchesAccount;
      final matchesProgram =
          _selectedProgram == 'All programs' ||
          student.program == _selectedProgram;
      final matchesStatus =
          _selectedStatus == null ||
          EnrollmentVerificationDemoData.forStudent(student.studentId).status ==
              _selectedStatus;
      return matchesYear &&
          matchesSearch &&
          matchesProgram &&
          matchesStatus &&
          matchesAccount;
    }).toList();
  }

  Widget _filterDropdown({
    required String label,
    required String value,
    required List<String> options,
    required ValueChanged<String> onChanged,
  }) {
    return SizedBox(
      width: 190,
      child: DropdownButtonFormField<String>(
        key: ValueKey('$label-$value'),
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label, isDense: true),
        items: [
          for (final option in options)
            DropdownMenuItem(value: option, child: Text(option)),
        ],
        onChanged: (next) {
          if (next != null) {
            setState(() {
              _page = 0;
              onChanged(next);
            });
          }
        },
      ),
    );
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _selectedYear = 'All years';
      _selectedProgram = 'All programs';
      _selectedStatus = null;
      _selectedAccountStatus = null;
      _page = 0;
    });
  }

  void _openStudent(DemoManagedStudent student) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => StudentProfilePreviewPage(student: student),
      ),
    );
  }

  Widget _directoryTabs() => Wrap(
    spacing: 12,
    runSpacing: 8,
    children: [
      for (final (label, icon, teachers) in [
        ('Student Directory', Icons.school_outlined, false),
        ('Teacher Directory', Icons.groups_outlined, true),
      ])
        Semantics(
          selected: _showTeachers == teachers,
          child: _showTeachers == teachers
              ? FilledButton.icon(
                  onPressed: () {},
                  icon: Icon(icon),
                  label: Text(label),
                )
              : OutlinedButton.icon(
                  onPressed: () {
                    FocusScope.of(context).unfocus();
                    setState(() {
                      _showTeachers = teachers;
                      if (teachers) _teacherVisited = true;
                    });
                  },
                  icon: Icon(icon),
                  label: Text(label),
                ),
        ),
    ],
  );

  Widget _teacherContent() => LiveSession.isLive
      ? const TeacherDirectoryPage(embedded: true)
      : const LnuCard(
          child: Text(
            'Teacher records are available to Guidance Personnel in live mode.',
          ),
        );

  void _openReview({String? studentId}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => EnrollmentReviewPage(initialStudentId: studentId),
      ),
    );
  }

  Widget _buildWebBody(
    BuildContext context,
    List<DemoManagedStudent> students,
  ) {
    final palette = context.palette;
    final programs = [
      'All programs',
      ...{for (final s in _source) s.program},
    ];
    final statusLabels = [
      'All statuses',
      for (final s in EnrollmentStatus.values) s.label,
    ];
    final filtersActive =
        _searchController.text.trim().isNotEmpty ||
        _selectedYear != 'All years' ||
        _selectedProgram != 'All programs' ||
        _selectedStatus != null;
    final accountFiltersActive =
        filtersActive || _selectedAccountStatus != null;

    return LnuPageLayout(
      maxWidth: 1400,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const GuidancePageBanner(
            title: 'Student and Teacher Directory',
            icon: Icons.groups_outlined,
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(child: _directoryTabs()),
              const SizedBox(width: 12),
              ValueListenableBuilder<Map<String, EnrollmentRequest>>(
                valueListenable: EnrollmentVerificationDemoData.requests,
                builder: (context, requests, _) {
                  final pending = requests.values
                      .where((r) => r.status == EnrollmentStatus.pending)
                      .length;
                  return FilledButton.icon(
                    onPressed: _openReview,
                    icon: Badge(
                      isLabelVisible: pending > 0,
                      label: Text('$pending'),
                      child: const Icon(Icons.fact_check_outlined),
                    ),
                    label: const Text('Verify Enrollment'),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (_teacherVisited)
            Offstage(offstage: !_showTeachers, child: _teacherContent()),
          if (!_showTeachers) ...[
            if (LiveSession.isLive) _permissionNotice(),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 340,
                  child: TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() => _page = 0),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      labelText: 'Search students',
                      hintText: 'Name, student ID, or email',
                      isDense: true,
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _page = 0);
                              },
                              icon: const Icon(Icons.close),
                            ),
                    ),
                  ),
                ),
                _filterDropdown(
                  label: 'Year level',
                  value: _selectedYear,
                  options: _yearLevels,
                  onChanged: (v) => _selectedYear = v,
                ),
                _filterDropdown(
                  label: 'Program',
                  value: _selectedProgram,
                  options: programs,
                  onChanged: (v) => _selectedProgram = v,
                ),
                _filterDropdown(
                  label: 'Verification status',
                  value: _selectedStatus?.label ?? 'All statuses',
                  options: statusLabels,
                  onChanged: (v) => _selectedStatus = EnrollmentStatus.values
                      .where((s) => s.label == v)
                      .firstOrNull,
                ),
                if (LiveSession.isLive)
                  _filterDropdown(
                    label: 'Account status',
                    value: _selectedAccountStatus?.label ?? 'All accounts',
                    options: [
                      'All accounts',
                      ...StudentAccountStatus.values.map((s) => s.label),
                    ],
                    onChanged: (v) =>
                        _selectedAccountStatus = StudentAccountStatus.values
                            .where((s) => s.label == v)
                            .firstOrNull,
                  ),
                TextButton.icon(
                  onPressed: accountFiltersActive ? _resetFilters : null,
                  icon: const Icon(Icons.restart_alt, size: 18),
                  label: const Text('Reset filters'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (students.isEmpty)
              const _EmptySearchState()
            else
              StudentsTable(
                students: students,
                page: _page,
                pageSize: _pageSize,
                pageSizes: const [3, 5, 10],
                onPage: (page) => setState(() => _page = page),
                onPageSize: (size) => setState(() {
                  _pageSize = size;
                  _page = 0;
                }),
                onView: _openStudent,
                onReview: (student) =>
                    _openReview(studentId: student.studentId),
                accountStatus: LiveSession.isLive ? _accountStatus : null,
                onChangeStatus: _canManageStudentStatus && !_changingStatus
                    ? _changeStatus
                    : null,
                onStatusHistory: _canManageStudentStatus
                    ? _viewStatusHistory
                    : null,
              ),
            const SizedBox(height: 16),
            if (!LiveSession.isLive)
              Row(
                children: [
                  Icon(Icons.info_outline, size: 16, color: palette.muted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Demo Mode: student records and verification states are fictional, local and not saved.',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: palette.muted),
                    ),
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<StudentRecord>>(
      valueListenable: LiveSession.roster,
      builder: (context, _, _) => _buildPage(context),
    );
  }

  Widget _buildPage(BuildContext context) {
    final web = LnuShellScope.hidesAppBar(context);
    final students = _filteredStudents(web: web);
    final live = LiveSession.isLive;

    return Scaffold(
      appBar: web
          ? null
          : AppBar(
              toolbarHeight:
                  72 * (MediaQuery.textScalerOf(context).scale(16) / 16),
              leading: IconButton(
                tooltip: 'Back to dashboard',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back),
              ),
              title: const Text(
                'Student and Teacher Directory',
                style: TextStyle(fontSize: 16),
                softWrap: true,
                overflow: TextOverflow.visible,
              ),
              actions: [
                if (!live && MediaQuery.sizeOf(context).width >= 700)
                  const Padding(
                    padding: EdgeInsets.only(right: 16),
                    child: Center(child: _DemoBadge()),
                  ),
              ],
            ),
      body: web
          ? _buildWebBody(context, students)
          : LnuPageLayout(
              maxWidth: 1400,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!live && MediaQuery.sizeOf(context).width < 700) ...[
                    const _DemoBadge(),
                    const SizedBox(height: 12),
                  ],
                  FilledButton.icon(
                    onPressed: _openReview,
                    icon: const Icon(Icons.fact_check_outlined),
                    label: const Text('Verify Enrollment'),
                  ),
                  const SizedBox(height: 18),
                  _directoryTabs(),
                  const SizedBox(height: 18),
                  if (_teacherVisited)
                    Offstage(
                      offstage: !_showTeachers,
                      child: _teacherContent(),
                    ),
                  if (!_showTeachers) ...[
                    if (live) _permissionNotice(),
                    TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        labelText: 'Search students',
                        hintText: 'Name, student ID, or program',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _searchController.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear search',
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {});
                                },
                                icon: const Icon(Icons.close),
                              ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(right: 4),
                          child: Text(
                            'Year level',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        for (final year in _yearLevels)
                          FilterChip(
                            label: Text(year),
                            selected: _selectedYear == year,
                            onSelected: (_) =>
                                setState(() => _selectedYear = year),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    if (live) ...[
                      _filterDropdown(
                        label: 'Account status',
                        value: _selectedAccountStatus?.label ?? 'All accounts',
                        options: [
                          'All accounts',
                          ...StudentAccountStatus.values.map((s) => s.label),
                        ],
                        onChanged: (v) =>
                            _selectedAccountStatus = StudentAccountStatus.values
                                .where((s) => s.label == v)
                                .firstOrNull,
                      ),
                      const SizedBox(height: 18),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${students.length} ${students.length == 1 ? 'student' : 'students'}',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (students.isEmpty)
                      const _EmptySearchState()
                    else
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final columns = constraints.maxWidth >= 760 ? 2 : 1;
                          const spacing = 12.0;
                          final itemWidth =
                              (constraints.maxWidth - (columns - 1) * spacing) /
                              columns;

                          return Wrap(
                            spacing: spacing,
                            runSpacing: spacing,
                            children: [
                              for (final student in students)
                                SizedBox(
                                  width: itemWidth,
                                  child: _StudentDirectoryCard(
                                    student: student,
                                    accountStatus: live
                                        ? _accountStatus(student)
                                        : null,
                                    onChangeStatus:
                                        _canManageStudentStatus &&
                                            !_changingStatus
                                        ? () => _changeStatus(student)
                                        : null,
                                    onStatusHistory: _canManageStudentStatus
                                        ? () => _viewStatusHistory(student)
                                        : null,
                                    onTap: () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (context) =>
                                            StudentProfilePreviewPage(
                                              student: student,
                                            ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    const SizedBox(height: 20),
                    if (!live) const _DemoNotice(),
                  ],
                ],
              ),
            ),
    );
  }
}

class _StatusHistoryDialog extends StatefulWidget {
  const _StatusHistoryDialog({required this.student});
  final DemoManagedStudent student;
  @override
  State<_StatusHistoryDialog> createState() => _StatusHistoryDialogState();
}

class _StatusHistoryDialogState extends State<_StatusHistoryDialog> {
  late Future<List<StudentStatusAudit>> _history;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _history = StudentStatusAdmin.instance.history(widget.student.uid!);
  }

  String _statusLabel(String status) =>
      StudentAccountStatus.values
          .where((value) => value.name == status)
          .firstOrNull
          ?.label ??
      status;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Account status history: ${widget.student.fullName}'),
    content: SizedBox(
      width: 540,
      child: FutureBuilder<List<StudentStatusAudit>>(
        future: _history,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            final error = snapshot.error;
            final message = error is StudentStatusAdminException
                ? error.message
                : error is FirebaseAuthException
                ? 'Could not verify your session.'
                : 'Could not load status history. Try again.';
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(message),
                TextButton(
                  onPressed: () => setState(_load),
                  child: const Text('Retry'),
                ),
              ],
            );
          }
          final events = snapshot.data!;
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Showing the latest 50 recorded changes. Earlier changes may not have been recorded.',
                ),
                const SizedBox(height: 12),
                if (events.isEmpty) const Text('No recorded status changes.'),
                for (final event in events)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_statusLabel(event.previousStatus)} → ${_statusLabel(event.newStatus)}',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        Text(
                          'Changed by: ${event.actorEmail} (${event.actorUid})',
                        ),
                        Text(
                          'When: ${MaterialLocalizations.of(context).formatMediumDate(event.createdAt)}, '
                          '${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(event.createdAt))}',
                        ),
                        Text('Reason: ${event.reason}'),
                        Text(
                          'Verification reference: ${event.verificationReference ?? 'Not recorded'}',
                        ),
                        if (event.revocationStatus != null)
                          Text('Session revocation: ${event.revocationStatus}'),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Close'),
      ),
    ],
  );
}

class _RestrictionDetailsDialog extends StatefulWidget {
  const _RestrictionDetailsDialog({required this.name});
  final String name;

  @override
  State<_RestrictionDetailsDialog> createState() =>
      _RestrictionDetailsDialogState();
}

class _RestrictionDetailsDialogState extends State<_RestrictionDetailsDialog> {
  final _reason = TextEditingController();
  final _reference = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  StudentAccountStatus _status = StudentAccountStatus.inactive;
  bool _verified = false;

  @override
  void dispose() {
    _reason.dispose();
    _reference.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Change status: ${widget.name}'),
    content: SingleChildScrollView(
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Verify the official university record through the authorized process. A reference does not itself prove verification.',
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<StudentAccountStatus>(
              initialValue: _status,
              decoration: const InputDecoration(
                labelText: 'New account status',
              ),
              items: [
                for (final item in [
                  StudentAccountStatus.inactive,
                  StudentAccountStatus.graduated,
                  StudentAccountStatus.transferred,
                ])
                  DropdownMenuItem(value: item, child: Text(item.label)),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _status = value);
              },
            ),
            TextFormField(
              controller: _reason,
              decoration: const InputDecoration(labelText: 'Reason'),
              maxLength: 1000,
              validator: (value) => (value?.trim().length ?? 0) < 10
                  ? 'Enter at least 10 characters.'
                  : null,
            ),
            TextFormField(
              controller: _reference,
              decoration: const InputDecoration(
                labelText: 'Official verification reference',
              ),
              maxLength: 200,
              validator: (value) => (value?.trim().length ?? 0) < 6
                  ? 'Enter a reference of at least 6 characters.'
                  : null,
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'I verified the official record using the authorized process.',
              ),
              value: _verified,
              onChanged: (value) => setState(() => _verified = value ?? false),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: !_verified
            ? null
            : () {
                if (_formKey.currentState!.validate()) {
                  Navigator.pop(context, (
                    status: _status,
                    reason: _reason.text.trim(),
                    reference: _reference.text.trim(),
                  ));
                }
              },
        child: const Text('Continue'),
      ),
    ],
  );
}

class _StudentDirectoryCard extends StatelessWidget {
  const _StudentDirectoryCard({
    required this.student,
    required this.onTap,
    this.accountStatus,
    this.onChangeStatus,
    this.onStatusHistory,
  });

  final DemoManagedStudent student;
  final VoidCallback onTap;
  final StudentAccountStatus? accountStatus;
  final VoidCallback? onChangeStatus;
  final VoidCallback? onStatusHistory;

  @override
  Widget build(BuildContext context) {
    final initials = student.fullName
        .split(' ')
        .map((part) => part[0])
        .take(2)
        .join();

    return LnuCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: context.palette.primary.withValues(alpha: 0.1),
            child: Text(
              initials,
              style: TextStyle(
                color: context.palette.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  student.fullName,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  '${student.studentId} · ${student.yearLevel}',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: context.palette.muted),
                ),
                const SizedBox(height: 3),
                Text(
                  student.program,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (accountStatus != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Account: ${accountStatus!.label}',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ],
                if (onChangeStatus != null)
                  TextButton(
                    onPressed: onChangeStatus,
                    child: const Text('Change status'),
                  ),
                if (onStatusHistory != null)
                  TextButton(
                    onPressed: onStatusHistory,
                    child: const Text('Status history'),
                  ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: context.palette.muted),
        ],
      ),
    );
  }
}

class _EmptySearchState extends StatelessWidget {
  const _EmptySearchState();

  @override
  Widget build(BuildContext context) {
    return LnuCard(
      child: Center(
        child: Column(
          children: [
            Icon(
              Icons.person_search_outlined,
              size: 36,
              color: context.palette.muted,
            ),
            const SizedBox(height: 10),
            Text('No students match these filters.'),
            const SizedBox(height: 4),
            Text(
              'Try another name, ID, program, or year level.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: context.palette.muted),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _DemoBadge extends StatelessWidget {
  const _DemoBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3D6),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Text(
        'DEMO DATA',
        style: TextStyle(
          color: AppColors.darkMaroon,
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
      ),
    );
  }
}

class _DemoNotice extends StatelessWidget {
  const _DemoNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7E6),
        border: Border.all(color: const Color(0xFFE9D5A1)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: AppColors.darkMaroon, size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Demo Mode: student details are demo data. Search and filters run locally.',
              style: TextStyle(color: AppColors.darkText),
            ),
          ),
        ],
      ),
    );
  }
}
