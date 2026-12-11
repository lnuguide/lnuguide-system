import 'package:flutter/material.dart';

import '../../../core/live/live_session.dart';
import '../../../core/live/student_repository.dart';
import '../../../demo/enrollment_verification_data.dart';
import '../../../demo/guidance_dashboard_data.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import '../../../shared/widgets/lnu_verification_badge.dart';
import '../../../shared/widgets/student_load_preview.dart';

class EnrollmentReviewPage extends StatefulWidget {
  const EnrollmentReviewPage({super.key, this.initialStudentId});
  final String? initialStudentId;
  @override
  State<EnrollmentReviewPage> createState() => _EnrollmentReviewPageState();
}

class _EnrollmentReviewPageState extends State<EnrollmentReviewPage> {
  final _searchController = TextEditingController();
  EnrollmentStatus? _filter = EnrollmentStatus.pending;
  String? _selectedId;
  bool _confirmed = false;
  bool _working = false;

  @override
  void initState() {
    super.initState();
    _selectedId = widget.initialStudentId;
    if (_selectedId != null) {
      if (EnrollmentVerificationDemoData.forStudent(_selectedId!).status !=
          EnrollmentStatus.pending) {
        _filter = null;
      }
      _load(_selectedId!);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<DemoManagedStudent> get _students => LiveSession.isLive
      ? [for (final r in LiveSession.roster.value) LiveSession.asManaged(r)]
      : GuidanceDashboardDemoData.students;

  void _load(String id) {
    if (!LiveSession.isLive) return;
    final record = LiveSession.roster.value
        .where((r) => r.studentId == id)
        .firstOrNull;
    if (record != null) LiveSession.ensureStudentLoad(record);
  }

  Future<void> _decide(DemoManagedStudent student, bool approve) async {
    String? reason;
    if (approve) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Approve verification?'),
          content: Text(
            'Approve ${student.fullName} after reviewing the Student Load and confirming enrollment?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Approve Verification'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    } else {
      reason = await showDialog<String>(
        context: context,
        builder: (_) => const _RejectDialog(),
      );
      if (reason == null || !mounted) return;
    }
    setState(() => _working = true);
    try {
      if (LiveSession.isLive) {
        final record = LiveSession.roster.value.firstWhere(
          (r) => r.studentId == student.studentId,
        );
        await StudentRepository.instance.decide(
          uid: record.uid,
          approve: approve,
          reason: reason,
          reviewerEmail: LiveSession.user!.email,
        );
      } else {
        final ok = approve
            ? EnrollmentVerificationDemoData.approve(
                student.studentId,
                'Demo reviewer',
              )
            : EnrollmentVerificationDemoData.reject(
                student.studentId,
                reason!,
                'Demo reviewer',
              );
        if (!ok) {
          throw const StudentRepositoryException(
            'This request has already been decided.',
          );
        }
      }
      if (mounted) {
        setState(() => _confirmed = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              approve ? 'Verification approved.' : 'Verification rejected.',
            ),
          ),
        );
      }
    } on StudentRepositoryException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Verify Enrollment')),
    body: ValueListenableBuilder<Map<String, EnrollmentRequest>>(
      valueListenable: EnrollmentVerificationDemoData.requests,
      builder: (context, _, _) {
        final query = _searchController.text.trim().toLowerCase();
        bool matchesSearch(DemoManagedStudent student) =>
            query.isEmpty ||
            student.fullName.toLowerCase().contains(query) ||
            student.studentId.toLowerCase().contains(query) ||
            student.email.toLowerCase().contains(query);
        final students = _students.where((s) {
          final status = EnrollmentVerificationDemoData.forStudent(s.studentId)
              .status;
          return status != EnrollmentStatus.notSubmitted &&
              (_filter == null || status == _filter) &&
              matchesSearch(s);
        }).toList();
        final selected = _students
            .where((s) => s.studentId == _selectedId && matchesSearch(s))
            .firstOrNull;
        return LnuPageLayout(
          maxWidth: 1400,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Enrollment verification requests',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              const Text(
                'Review the Student Load and confirm enrollment manually before approval.',
              ),
              if (!LiveSession.isLive)
                const Text('Demo Mode: decisions are not saved or sent.'),
              const SizedBox(height: 12),
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() => _confirmed = false),
                decoration: InputDecoration(
                  labelText: 'Search requests',
                  hintText: 'Student name, ID, or email',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () => setState(() {
                            _searchController.clear();
                            _confirmed = false;
                          }),
                          icon: const Icon(Icons.clear),
                        ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  for (final (label, status) in <(String, EnrollmentStatus?)>[
                    ('Pending', EnrollmentStatus.pending),
                    ('Verified', EnrollmentStatus.verified),
                    ('Rejected', EnrollmentStatus.rejected),
                    ('All', null),
                  ])
                    ChoiceChip(
                      label: Text(label),
                      selected: _filter == status,
                      onSelected: (_) => setState(() => _filter = status),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final list = Column(
                    children: [
                      if (students.isEmpty)
                        const LnuCard(
                          child: Text(
                            'No verification requests match your search and filter.',
                          ),
                        ),
                      for (final student in students)
                        Card(
                          child: ListTile(
                            title: Text(student.fullName),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(student.studentId),
                                const SizedBox(height: 4),
                                LnuVerificationBadge(
                                  status:
                                      EnrollmentVerificationDemoData.forStudent(
                                        student.studentId,
                                      ).status,
                                ),
                              ],
                            ),
                            selected: _selectedId == student.studentId,
                            onTap: () {
                              setState(() {
                                _selectedId = student.studentId;
                                _confirmed = false;
                              });
                              _load(student.studentId);
                            },
                          ),
                        ),
                    ],
                  );
                  final detail = selected == null
                      ? const LnuCard(
                          child: Text('Select a request to review it.'),
                        )
                      : _detail(selected);
                  return constraints.maxWidth < 900
                      ? Column(
                          children: [list, const SizedBox(height: 16), detail],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(width: 340, child: list),
                            const SizedBox(width: 20),
                            Expanded(child: detail),
                          ],
                        );
                },
              ),
            ],
          ),
        );
      },
    ),
  );

  Widget _detail(DemoManagedStudent student) {
    final request = EnrollmentVerificationDemoData.forStudent(
      student.studentId,
    );
    final pending = request.status == EnrollmentStatus.pending;
    final document = request.loadDocument;
    final filename = request.loadFileName;
    final canApprove = document != null && filename != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LnuCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                student.fullName,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(
                '${student.studentId} · ${student.yearLevel} · ${student.program}',
              ),
              Text(student.email),
              Text(
                'Submitted: ${EnrollmentVerificationDemoData.formatDateTime(request.submittedAt)}',
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        LnuCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Student Load',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (filename == null)
                const Text(
                  'No Student Load has been submitted. The student must upload one before approval.',
                )
              else if (document != null) ...[
                Text(filename),
                const SizedBox(height: 8),
                StudentLoadPreview(bytes: document, fileName: filename),
              ] else if (LiveSession.isLive)
                ValueListenableBuilder<Map<String, String>>(
                  valueListenable: LiveSession.loadErrors,
                  builder: (context, errors, _) {
                    final record = LiveSession.roster.value
                        .where((r) => r.studentId == student.studentId)
                        .firstOrNull;
                    final error = errors[record?.uid];
                    return Column(
                      children: [
                        Text(error ?? 'Loading Student Load…'),
                        if (error != null && record != null)
                          TextButton(
                            onPressed: () =>
                                LiveSession.ensureStudentLoad(record),
                            child: const Text('Try again'),
                          ),
                      ],
                    );
                  },
                )
              else
                const Text('No document is attached to this demo record.'),
            ],
          ),
        ),
        const SizedBox(height: 16),
        LnuCard(
          child: pending
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CheckboxListTile(
                      value: _confirmed,
                      onChanged: canApprove && !_working
                          ? (v) => setState(() => _confirmed = v ?? false)
                          : null,
                      title: const Text(
                        'I reviewed the Student Load and confirmed enrollment using an authorized university procedure.',
                      ),
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton(
                          onPressed: canApprove && _confirmed && !_working
                              ? () => _decide(student, true)
                              : null,
                          child: const Text('Approve Verification'),
                        ),
                        OutlinedButton(
                          onPressed: _working
                              ? null
                              : () => _decide(student, false),
                          child: const Text('Reject Verification'),
                        ),
                      ],
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Decision recorded'),
                    Text('Reviewed by: ${request.reviewedBy ?? '—'}'),
                    if (request.rejectionReason != null)
                      Text('Reason: ${request.rejectionReason}'),
                  ],
                ),
        ),
      ],
    );
  }
}

class _RejectDialog extends StatefulWidget {
  const _RejectDialog();
  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
  final _reason = TextEditingController();
  String? _error;
  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Reject verification?'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'The student will see this reason and can upload a corrected Student Load.',
        ),
        TextField(
          controller: _reason,
          maxLines: 3,
          maxLength: 500,
          decoration: InputDecoration(
            labelText: 'Rejection reason',
            errorText: _error,
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          final reason = _reason.text.trim();
          if (reason.isEmpty) {
            setState(
              () => _error = 'Enter a reason so the student knows what to fix.',
            );
            return;
          }
          Navigator.pop(context, reason);
        },
        child: const Text('Reject Verification'),
      ),
    ],
  );
}
