import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/live/student_account_status.dart';
import '../../../../demo/enrollment_verification_data.dart';
import '../../../../demo/guidance_dashboard_data.dart';
import '../../../../shared/widgets/lnu_verification_badge.dart';

const _columnFlex = [23, 15, 11, 20, 24, 16, 18, 36];
const _headers = [
  'Student Name',
  'Student ID',
  'Year Level',
  'Program',
  'Email Address',
  'Contact Number',
  'Verification Status',
  'Actions',
];
const _minTableWidth = 1240.0;
const _rowHeight = 60.0;

/// Full-width responsive students table with pagination. It scrolls
/// horizontally when the window is narrower than the table.
class StudentsTable extends StatelessWidget {
  const StudentsTable({
    super.key,
    required this.students,
    required this.page,
    required this.pageSize,
    required this.pageSizes,
    required this.onPage,
    required this.onPageSize,
    required this.onView,
    required this.onReview,
    this.accountStatus,
    this.onChangeStatus,
    this.onStatusHistory,
  });

  final List<DemoManagedStudent> students;
  final int page;
  final int pageSize;
  final List<int> pageSizes;
  final ValueChanged<int> onPage;
  final ValueChanged<int> onPageSize;
  final ValueChanged<DemoManagedStudent> onView;
  final ValueChanged<DemoManagedStudent> onReview;
  final StudentAccountStatus? Function(DemoManagedStudent)? accountStatus;
  final ValueChanged<DemoManagedStudent>? onChangeStatus;
  final ValueChanged<DemoManagedStudent>? onStatusHistory;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final pageCount = (students.length / pageSize).ceil().clamp(1, 1 << 20);
    final current = page.clamp(0, pageCount - 1);
    final start = current * pageSize;
    final end = (start + pageSize).clamp(0, students.length);
    final rows = students.sublist(start, end);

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
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth < _minTableWidth
                    ? _minTableWidth
                    : constraints.maxWidth;
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: width,
                    child: Column(
                      children: [
                        const _HeaderRow(),
                        for (final student in rows)
                          _StudentRow(
                            student: student,
                            onView: () => onView(student),
                            onReview: () => onReview(student),
                            accountStatus: accountStatus?.call(student),
                            onChangeStatus: onChangeStatus == null
                                ? null
                                : () => onChangeStatus!(student),
                            onStatusHistory: onStatusHistory == null
                                ? null
                                : () => onStatusHistory!(student),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
            DirectoryPaginationBar(
              total: students.length,
              start: start,
              end: end,
              page: current,
              pageCount: pageCount,
              pageSize: pageSize,
              pageSizes: pageSizes,
              onPage: onPage,
              onPageSize: onPageSize,
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: palette.background,
        border: Border(bottom: BorderSide(color: palette.border)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < _headers.length; i++)
            Expanded(
              flex: _columnFlex[i],
              child: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Text(
                  _headers[i],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: palette.muted,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StudentRow extends StatelessWidget {
  const _StudentRow({
    required this.student,
    required this.onView,
    required this.onReview,
    this.accountStatus,
    this.onChangeStatus,
    this.onStatusHistory,
  });

  final DemoManagedStudent student;
  final VoidCallback onView;
  final VoidCallback onReview;
  final StudentAccountStatus? accountStatus;
  final VoidCallback? onChangeStatus;
  final VoidCallback? onStatusHistory;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final cellStyle = theme.textTheme.bodyMedium;

    Widget cell(int index, Widget child) => Expanded(
      flex: _columnFlex[index],
      child: Padding(
        padding: const EdgeInsets.only(right: 12),
        child: Align(alignment: Alignment.centerLeft, child: child),
      ),
    );

    Widget text(String value, {TextStyle? style, int index = 0}) => Text(
      value,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style ?? cellStyle,
    );

    return ValueListenableBuilder<Map<String, EnrollmentRequest>>(
      valueListenable: EnrollmentVerificationDemoData.requests,
      builder: (context, _, _) {
        final status = EnrollmentVerificationDemoData.forStudent(
          student.studentId,
        ).status;
        return InkWell(
          onTap: onView,
          hoverColor: palette.primary.withValues(alpha: 0.05),
          child: Container(
            height: _rowHeight,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: palette.border)),
            ),
            child: Row(
              children: [
                cell(
                  0,
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: palette.primary.withValues(alpha: 0.1),
                        child: Text(
                          student.fullName
                              .split(' ')
                              .map((p) => p[0])
                              .take(2)
                              .join(),
                          style: TextStyle(
                            color: palette.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: text(
                          student.fullName,
                          style: cellStyle?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                cell(1, text(student.studentId)),
                cell(2, text(student.yearLevel)),
                cell(3, text(student.program)),
                cell(4, text(student.email)),
                cell(5, text(student.contactNumber)),
                cell(
                  6,
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LnuVerificationBadge(status: status),
                      if (accountStatus != null)
                        Text(
                          'Account: ${accountStatus!.label}',
                          style: theme.textTheme.labelSmall,
                        ),
                    ],
                  ),
                ),
                cell(
                  7,
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      TextButton(
                        onPressed: onView,
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        child: const Text('View Details'),
                      ),
                      if (onChangeStatus != null)
                        IconButton(
                          tooltip: 'Change status',
                          onPressed: onChangeStatus,
                          icon: const Icon(Icons.manage_accounts_outlined),
                          visualDensity: VisualDensity.compact,
                        ),
                      if (onStatusHistory != null)
                        IconButton(
                          tooltip: 'Status history',
                          onPressed: onStatusHistory,
                          icon: const Icon(Icons.history),
                          visualDensity: VisualDensity.compact,
                        ),
                      if (status == EnrollmentStatus.pending)
                        IconButton(
                          tooltip: 'Review verification',
                          visualDensity: VisualDensity.compact,
                          onPressed: onReview,
                          icon: const Icon(Icons.fact_check_outlined, size: 20),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class DirectoryPaginationBar extends StatelessWidget {
  const DirectoryPaginationBar({
    super.key,
    required this.total,
    required this.start,
    required this.end,
    required this.page,
    required this.pageCount,
    required this.pageSize,
    required this.pageSizes,
    required this.onPage,
    required this.onPageSize,
  });

  final int total;
  final int start;
  final int end;
  final int page;
  final int pageCount;
  final int pageSize;
  final List<int> pageSizes;
  final ValueChanged<int> onPage;
  final ValueChanged<int> onPageSize;

  @override
  Widget build(BuildContext context) {
    final muted = context.palette.muted;
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(color: muted);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Wrap(
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        children: [
          Text('Rows per page', style: style),
          DropdownButton<int>(
            value: pageSize,
            underline: const SizedBox.shrink(),
            isDense: true,
            items: [
              for (final size in pageSizes)
                DropdownMenuItem(value: size, child: Text('$size')),
            ],
            onChanged: (value) {
              if (value != null) onPageSize(value);
            },
          ),
          Text(
            total == 0 ? '0 of 0' : '${start + 1}–$end of $total',
            style: style,
          ),
          IconButton(
            tooltip: 'Previous page',
            onPressed: page > 0 ? () => onPage(page - 1) : null,
            icon: const Icon(Icons.chevron_left),
          ),
          IconButton(
            tooltip: 'Next page',
            onPressed: page < pageCount - 1 ? () => onPage(page + 1) : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }
}
