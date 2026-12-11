import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/live/live_session.dart';
import '../../../core/theme/app_colors.dart';
import '../../../demo/guidance_dashboard_data.dart';
import '../../../demo/assessment_forms_data.dart';
import 'assessment_responses_pages.dart';
import '../../../demo/enrollment_verification_data.dart';
import '../../../shared/widgets/lnu_verification_badge.dart';
import 'enrollment_review_page.dart';
import 'student_directory_responses.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import '../../../shared/widgets/lnu_section_header.dart';

class StudentProfilePreviewPage extends StatelessWidget {
  const StudentProfilePreviewPage({super.key, required this.student});

  final DemoManagedStudent student;

  void _openRecord(BuildContext context, AssessmentRecordRow record) {
    final submission = record.submission;
    if (submission != null) {
      openStudentResponses(context, submission);
      return;
    }
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(record.title),
        content: Text(
          record.status == 'In progress'
              ? 'This assessment is in progress. Responses appear here after the student submits.'
              : 'No responses yet. They appear here after the student submits.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to student directory',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Student profile'),
        actions: [
          if (!LiveSession.isLive)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: Center(child: _DemoBadge()),
            ),
        ],
      ),
      body: LnuPageLayout(
        maxWidth: 900,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ProfileHeader(student: student),
            const SizedBox(height: 20),
            const LnuSectionHeader(title: 'Profile information'),
            const SizedBox(height: 12),
            _ProfileInformation(student: student),
            const SizedBox(height: 24),
            if (LiveSession.isLive)
              StudentDirectoryResponses(studentUid: student.uid)
            else ...[
              const LnuSectionHeader(
                title: 'Assessment records',
                description: 'Submitted responses are read-only. No interpretation is provided.',
              ),
              const SizedBox(height: 12),
              ListenableBuilder(
                listenable: AssessmentFormsStore.revision,
                builder: (context, _) {
                  final records = AssessmentFormsStore.recordsFor(student);
                  if (MediaQuery.sizeOf(context).width >= 1000) {
                    return _AssessmentRecordsTable(
                      records: records,
                      onView: (record) => _openRecord(context, record),
                    );
                  }
                  return Column(
                    children: [
                      for (final record in records) ...[
                        _AssessmentRecordCard(
                          record: record,
                          onTap: () => _openRecord(context, record),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  );
                },
              ),
            ],
            const SizedBox(height: 12),
            if (!LiveSession.isLive)
              ListenableBuilder(
                listenable: AssessmentFormsStore.revision,
                builder: (context, _) => _EvaluationRecords(
                  rows: AssessmentFormsStore.evaluationRecordsFor(student),
                ),
              ),
            const SizedBox(height: 12),
            if (!LiveSession.isLive) const _DemoNotice(),
          ],
        ),
      ),
    );
  }
}

/// Teacher evaluations are kept apart from psychological assessment records.
/// Anonymous evaluations show completion only; answers are never linked here.
class _EvaluationRecords extends StatelessWidget {
  const _EvaluationRecords({required this.rows});

  final List<EvaluationRecordRow> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        const LnuSectionHeader(
          title: 'Teacher Evaluations',
          description: 'Assigned evaluations and completion. Separate from assessment records.',
        ),
        const SizedBox(height: 12),
        for (final row in rows) ...[
          LnuCard(
            child: Row(
              children: [
                Icon(Symbols.rate_review_rounded, color: palette.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        row.title,
                        style: Theme.of(context).textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        row.subtitle,
                        style: TextStyle(color: palette.muted),
                      ),
                      if (row.anonymous)
                        Text(
                          'Anonymous: responses are not linked to this student.',
                          style: TextStyle(color: palette.muted),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (row.submission != null && !row.anonymous)
                  TextButton(
                    onPressed: () =>
                        openStudentResponses(context, row.submission!),
                    child: const Text('View evaluation'),
                  )
                else
                  Text(
                    row.completed ? 'Completed' : 'Not started',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: row.completed ? AppColors.success : palette.muted,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.student});

  final DemoManagedStudent student;

  @override
  Widget build(BuildContext context) {
    final initials = student.fullName
        .split(' ')
        .map((part) => part[0])
        .take(2)
        .join();

    return LnuCard(
      child: Row(
        children: [
          CircleAvatar(
            radius: 32,
            backgroundColor: context.palette.primary.withValues(alpha: 0.1),
            child: Text(
              initials,
              style: TextStyle(
                color: context.palette.primary,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  student.fullName,
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  '${student.studentId} · ${student.yearLevel}',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: context.palette.muted),
                ),
                const SizedBox(height: 3),
                Text(
                  student.program,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: context.palette.primary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileInformation extends StatelessWidget {
  const _ProfileInformation({required this.student});

  final DemoManagedStudent student;

  @override
  Widget build(BuildContext context) {
    return LnuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _InfoLine(
            icon: Icons.badge_outlined,
            label: 'Student ID',
            value: student.studentId,
          ),
          const Divider(height: 24),
          _InfoLine(
            icon: Icons.school_outlined,
            label: 'Year level and program',
            value: '${student.yearLevel} · ${student.program}',
          ),
          const Divider(height: 24),
          _InfoLine(
            icon: Icons.email_outlined,
            label: 'Email',
            value: student.email,
          ),
          const Divider(height: 24),
          _InfoLine(
            icon: Icons.phone_outlined,
            label: 'Contact number',
            value: student.contactNumber,
          ),
          const Divider(height: 24),
          ValueListenableBuilder<Map<String, EnrollmentRequest>>(
            valueListenable: EnrollmentVerificationDemoData.requests,
            builder: (context, _, _) {
              final status = EnrollmentVerificationDemoData.forStudent(
                student.studentId,
              ).status;
              return Row(
                children: [
                  Icon(
                    Icons.verified_user_outlined,
                    color: context.palette.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text('Enrollment verification'),
                        LnuVerificationBadge(status: status),
                      ],
                    ),
                  ),
                  if (status == EnrollmentStatus.pending)
                    TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (context) => EnrollmentReviewPage(
                            initialStudentId: student.studentId,
                          ),
                        ),
                      ),
                      child: const Text('Review'),
                    ),
                ],
              );
            },
          ),
          const Divider(height: 24),
          Row(
            children: [
              Icon(
                Icons.account_circle_outlined,
                color: context.palette.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Profile completion'),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: student.profileCompletion,
                      minHeight: 7,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text('${(student.profileCompletion * 100).round()}%'),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: context.palette.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: context.palette.muted),
              ),
              const SizedBox(height: 3),
              SelectableText(value),
            ],
          ),
        ),
      ],
    );
  }
}

class _AssessmentRecordsTable extends StatelessWidget {
  const _AssessmentRecordsTable({required this.records, required this.onView});

  final List<AssessmentRecordRow> records;
  final ValueChanged<AssessmentRecordRow> onView;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final header = theme.textTheme.labelMedium?.copyWith(
      color: palette.muted,
      fontWeight: FontWeight.w700,
    );

    Widget row(List<Widget> cells, {Color? color}) => Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: color,
        border: Border(bottom: BorderSide(color: palette.border)),
      ),
      child: Row(
        children: [
          Expanded(flex: 4, child: cells[0]),
          Expanded(flex: 2, child: cells[1]),
          Expanded(flex: 3, child: cells[2]),
          Expanded(flex: 4, child: cells[3]),
          Expanded(
            flex: 2,
            child: Align(alignment: Alignment.centerLeft, child: cells[4]),
          ),
        ],
      ),
    );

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
            row([
              Text('Assessment', style: header),
              Text('Status', style: header),
              Text('Date and time submitted', style: header),
              Text('Score / result', style: header),
              Text('Action', style: header),
            ], color: palette.background),
            for (final record in records)
              row([
                Text(
                  record.title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(record.status),
                Text(
                  EnrollmentVerificationDemoData.formatDateTime(
                    record.submission?.submittedAt,
                  ),
                  style: TextStyle(
                    color: record.submission == null ? palette.muted : null,
                  ),
                ),
                Text(record.result, style: TextStyle(color: palette.muted)),
                TextButton(
                  onPressed: () => onView(record),
                  child: const Text('View Responses'),
                ),
              ]),
          ],
        ),
      ),
    );
  }
}

class _AssessmentRecordCard extends StatelessWidget {
  const _AssessmentRecordCard({required this.record, required this.onTap});

  final AssessmentRecordRow record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isComplete = record.status == 'Completed';
    final statusColor = isComplete
        ? AppColors.success
        : record.status == 'In progress'
        ? context.palette.primary
        : context.palette.muted;

    return LnuCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(Icons.assignment_outlined, color: context.palette.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    record.title,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    record.submission == null
                        ? 'No responses yet.'
                        : '${EnrollmentVerificationDemoData.formatDateTime(record.submission!.submittedAt)} · ${record.result}',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: context.palette.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              record.status,
              style: TextStyle(
                color: statusColor,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, size: 20),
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
        'DEMO PROFILE',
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
              'Fictional profile and assessment examples. Sample results are not validated psychological interpretations and must not be used for real decisions.',
              style: TextStyle(color: AppColors.darkText),
            ),
          ),
        ],
      ),
    );
  }
}
