import 'package:flutter/material.dart';

import '../../../core/live/community_repository.dart';
import '../../../core/live/live_session.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import '../../../shared/widgets/lnu_section_header.dart';
import '../../../shared/widgets/lnu_shell_scope.dart';
import 'guidance_page_banner.dart';

/// Real emergency reports for Guidance Personnel, streamed from Firestore.
class EmergencyReportsLivePage extends StatefulWidget {
  const EmergencyReportsLivePage({super.key});

  @override
  State<EmergencyReportsLivePage> createState() =>
      _EmergencyReportsLivePageState();
}

class _EmergencyReportsLivePageState extends State<EmergencyReportsLivePage> {
  final _search = TextEditingController();
  String _status = 'all';
  String _priorityFilter = 'all';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _openReport(String id) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: 800,
          height: MediaQuery.sizeOf(context).height * .85,
          child: _ReportDetailPage(reportId: id),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final web = LnuShellScope.hidesAppBar(context);
    final palette = context.palette;
    return Scaffold(
      appBar: web
          ? null
          : AppBar(
              toolbarHeight:
                  96 * (MediaQuery.textScalerOf(context).scale(16) / 16),
              leading: IconButton(
                tooltip: 'Back',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back),
              ),
              title: const Text(
                'Emergency Support',
                style: TextStyle(fontSize: 16),
                softWrap: true,
                overflow: TextOverflow.visible,
              ),
            ),
      body: LnuPageLayout(
        maxWidth: 1400,
        child: ListenableBuilder(
          listenable: Listenable.merge([
            LiveSession.emergencyReports,
            LiveSession.roster,
            LiveSession.reportsReady,
            LiveSession.feedError,
          ]),
          builder: (context, _) {
            final reports = LiveSession.emergencyReports.value;
            final query = _search.text.trim().toLowerCase();
            final filtered = reports.where((r) {
              final current = LiveSession.roster.value
                  .where((s) => s.uid == r.studentUid)
                  .firstOrNull;
              return (_status == 'all' || r.status == _status) &&
                  (_priorityFilter == 'all' ||
                      (r.priority ?? 'unassigned') == _priorityFilter) &&
                  [
                    current?.fullName ?? r.studentName,
                    r.studentName,
                    r.studentId,
                    r.category,
                  ].any((field) => field.toLowerCase().contains(query));
            }).toList();
            filtered.sort((a, b) {
              final priority = (a.priority == 'urgent' ? 0 : 1).compareTo(
                b.priority == 'urgent' ? 0 : 1,
              );
              final review = (a.status == 'new' ? 0 : 1).compareTo(
                b.status == 'new' ? 0 : 1,
              );
              return priority != 0
                  ? priority
                  : review != 0
                  ? review
                  : (b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0))
                        .compareTo(
                          a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0),
                        );
            });
            return SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (web) ...[
                    const GuidancePageBanner(
                      title: 'Emergency Support',
                      icon: Icons.health_and_safety_outlined,
                    ),
                    const SizedBox(height: 20),
                  ],
                  LnuSectionHeader(
                    title: 'Reports',
                    description:
                        '${reports.length} ${reports.length == 1 ? 'report' : 'reports'}',
                  ),
                  const SizedBox(height: 14),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final narrow = constraints.maxWidth < 760;
                      final search = TextField(
                        controller: _search,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Search reports',
                          hintText: 'Student name, ID, or concern',
                          prefixIcon: Icon(Icons.search),
                        ),
                      );
                      final priority = DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _priorityFilter,
                        decoration: const InputDecoration(
                          labelText: 'Priority',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'all',
                            child: Text('All priorities'),
                          ),
                          DropdownMenuItem(
                            value: 'unassigned',
                            child: Text('Not assigned'),
                          ),
                          DropdownMenuItem(
                            value: 'normal',
                            child: Text('Normal'),
                          ),
                          DropdownMenuItem(
                            value: 'urgent',
                            child: Text('Urgent'),
                          ),
                        ],
                        onChanged: (value) =>
                            setState(() => _priorityFilter = value ?? 'all'),
                      );
                      final status = DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _status,
                        decoration: const InputDecoration(labelText: 'Status'),
                        items: [
                          const DropdownMenuItem(
                            value: 'all',
                            child: Text('All statuses'),
                          ),
                          for (final status in EmergencyReport.statuses)
                            DropdownMenuItem(
                              value: status,
                              child: Text(EmergencyReport.statusLabel(status)),
                            ),
                        ],
                        onChanged: (value) =>
                            setState(() => _status = value ?? 'all'),
                      );
                      if (narrow) {
                        return Column(
                          children: [
                            search,
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(child: priority),
                                const SizedBox(width: 12),
                                Expanded(child: status),
                              ],
                            ),
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(flex: 3, child: search),
                          const SizedBox(width: 12),
                          Expanded(child: priority),
                          const SizedBox(width: 12),
                          Expanded(child: status),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  if (!LiveSession.reportsReady.value && reports.isEmpty)
                    LnuCard(
                      child: Text(
                        LiveSession.feedError.value ?? 'Loading reports…',
                      ),
                    )
                  else if (filtered.isEmpty)
                    LnuCard(
                      child: Text(
                        reports.isEmpty
                            ? 'No reports have been submitted.'
                            : 'No reports match your filters.',
                      ),
                    ),
                  if (filtered.isNotEmpty)
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final columns = constraints.maxWidth >= 1000
                            ? 3
                            : constraints.maxWidth >= 640
                            ? 2
                            : 1;
                        const gap = 16.0;
                        final cardWidth =
                            (constraints.maxWidth - gap * (columns - 1)) /
                            columns;
                        return Wrap(
                          spacing: gap,
                          runSpacing: gap,
                          children: [
                            for (final r in filtered)
                              SizedBox(
                                width: cardWidth,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    border: r.priority == 'urgent'
                                        ? Border.all(
                                            color: palette.primary,
                                            width: 2,
                                          )
                                        : null,
                                  ),
                                  child: LnuCard(
                                    padding: EdgeInsets.zero,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(16),
                                      onTap: () => _openReport(r.id),
                                      child: Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Wrap(
                                              spacing: 8,
                                              runSpacing: 8,
                                              children: [
                                                Chip(
                                                  label: Text(
                                                    EmergencyReport.statusLabel(
                                                      r.status,
                                                    ),
                                                  ),
                                                  avatar: Icon(
                                                    r.status == 'new'
                                                        ? Icons.priority_high
                                                        : Icons
                                                              .check_circle_outline,
                                                    size: 18,
                                                  ),
                                                  backgroundColor:
                                                      r.status == 'new'
                                                      ? palette.primary
                                                            .withValues(
                                                              alpha: .10,
                                                            )
                                                      : null,
                                                ),
                                                Chip(
                                                  label: Text(
                                                    r.priority == 'urgent'
                                                        ? 'Urgent'
                                                        : r.priority == 'normal'
                                                        ? 'Normal priority'
                                                        : 'Priority not recorded',
                                                  ),
                                                  backgroundColor:
                                                      r.priority == 'urgent'
                                                      ? palette.primary
                                                            .withValues(
                                                              alpha: .16,
                                                            )
                                                      : null,
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 8),
                                            _ReportStudentName(
                                              report: r,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleSmall
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              '${r.category} · ${r.createdAt == null ? 'Submission time unavailable' : formatShortDateTime(r.createdAt!)}',
                                              style: TextStyle(
                                                color: palette.muted,
                                                fontSize: 12,
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              r.description,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 8),
                                            Wrap(
                                              spacing: 8,
                                              children: [
                                                TextButton.icon(
                                                  onPressed: () =>
                                                      _openReport(r.id),
                                                  icon: const Icon(
                                                    Icons.visibility_outlined,
                                                  ),
                                                  label: const Text(
                                                    'View details',
                                                  ),
                                                ),
                                                TextButton.icon(
                                                  onPressed: () =>
                                                      _openReport(r.id),
                                                  icon: const Icon(
                                                    Icons.edit_note,
                                                  ),
                                                  label: const Text(
                                                    'Update status / respond',
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ReportDetailPage extends StatefulWidget {
  const _ReportDetailPage({required this.reportId});

  final String reportId;

  @override
  State<_ReportDetailPage> createState() => _ReportDetailPageState();
}

class _ReportDetailPageState extends State<_ReportDetailPage> {
  final _note = TextEditingController();
  String? _status;
  String _priority = 'unassigned';
  bool _seeded = false;
  bool _saving = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _toast(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _save(EmergencyReport r) async {
    setState(() => _saving = true);
    try {
      await EmergencyReportRepository.instance.update(
        id: r.id,
        status: _status ?? r.status,
        followUpNote: _note.text,
        reviewerEmail: LiveSession.user!.email,
        priority: _priority,
      );
      if (mounted) _toast('Follow-up saved.');
    } on CommunityException catch (e) {
      if (mounted) _toast(e.message);
    }
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _delete(EmergencyReport r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete report?'),
        content: const Text('This permanently removes the report.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await EmergencyReportRepository.instance.delete(r.id);
      if (mounted) Navigator.of(context).pop();
    } on CommunityException catch (e) {
      _toast(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ValueListenableBuilder<List<EmergencyReport>>(
      valueListenable: LiveSession.emergencyReports,
      builder: (context, reports, _) {
        final matches = reports.where((r) => r.id == widget.reportId);
        if (matches.isEmpty) {
          return Scaffold(
            appBar: AppBar(title: const Text('Report')),
            body: const Center(
              child: Text('This report is no longer available.'),
            ),
          );
        }
        final r = matches.first;
        if (!_seeded) {
          _seeded = true;
          _status = r.status;
          _priority = r.priority ?? 'unassigned';
          _note.text = r.followUpNote;
        }
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Back',
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back),
            ),
            title: const Text('Report details'),
          ),
          body: LnuPageLayout(
            maxWidth: 800,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LnuCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _ReportStudentName(
                        report: r,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      ListenableBuilder(
                        listenable: LiveSession.roster,
                        builder: (context, _) {
                          final current = LiveSession.roster.value
                              .where((student) => student.uid == r.studentUid)
                              .firstOrNull;
                          if (current == null ||
                              current.fullName == r.studentName ||
                              r.studentName.isEmpty) {
                            return const SizedBox.shrink();
                          }
                          return Text(
                            'Name at submission: ${r.studentName}',
                            style: Theme.of(context).textTheme.bodySmall,
                          );
                        },
                      ),
                      Text(
                        '${r.studentId} · ${r.category}',
                        style: TextStyle(color: palette.muted),
                      ),
                      if (r.createdAt != null)
                        Text(
                          formatShortDateTime(r.createdAt!),
                          style: TextStyle(color: palette.muted, fontSize: 12),
                        ),
                      const SizedBox(height: 12),
                      Text(r.description),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                LnuCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: _status,
                        decoration: const InputDecoration(labelText: 'Status'),
                        items: [
                          for (final s in EmergencyReport.statuses)
                            DropdownMenuItem(
                              value: s,
                              child: Text(EmergencyReport.statusLabel(s)),
                            ),
                        ],
                        onChanged: (v) => setState(() => _status = v),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _priority,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Priority',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'unassigned',
                            child: Text('Not assigned'),
                          ),
                          DropdownMenuItem(
                            value: 'normal',
                            child: Text('Normal'),
                          ),
                          DropdownMenuItem(
                            value: 'urgent',
                            child: Text('Urgent'),
                          ),
                        ],
                        onChanged: (value) =>
                            setState(() => _priority = value ?? 'unassigned'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _note,
                        minLines: 3,
                        maxLines: 6,
                        maxLength: 1000,
                        decoration: const InputDecoration(
                          labelText: 'Follow-up notes (visible to the student)',
                          alignLabelWithHint: true,
                        ),
                      ),
                      FilledButton(
                        onPressed: _saving ? null : () => _save(r),
                        child: Text(_saving ? 'Saving…' : 'Save follow-up'),
                      ),
                      TextButton(
                        onPressed: () => _delete(r),
                        child: const Text('Delete report'),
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

class _ReportStudentName extends StatelessWidget {
  const _ReportStudentName({required this.report, required this.style});
  final EmergencyReport report;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: LiveSession.roster,
    builder: (context, _) {
      final current = LiveSession.roster.value
          .where((student) => student.uid == report.studentUid)
          .firstOrNull;
      final name = current?.fullName ?? report.studentName;
      return Text(name.isEmpty ? 'Student' : name, style: style);
    },
  );
}
