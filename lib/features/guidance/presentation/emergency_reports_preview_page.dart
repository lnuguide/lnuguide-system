import 'package:flutter/material.dart';

import '../../../core/live/live_session.dart';
import '../../../core/theme/app_colors.dart';
import 'emergency_reports_live_page.dart';
import '../../../demo/emergency_report_demo_data.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import '../../../shared/widgets/lnu_section_header.dart';
import '../../../shared/widgets/lnu_shell_scope.dart';
import 'guidance_page_banner.dart';

class EmergencyReportsPreviewPage extends StatelessWidget {
  const EmergencyReportsPreviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    if (LiveSession.isLive) return const EmergencyReportsLivePage();
    final reports = EmergencyReportDemoData.reports;
    final web = LnuShellScope.hidesAppBar(context);

    return Scaffold(
      appBar: web
          ? null
          : AppBar(
              toolbarHeight:
                  96 * (MediaQuery.textScalerOf(context).scale(16) / 16),
              leading: IconButton(
                tooltip: 'Back to dashboard',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back),
              ),
              title: const Text(
                'Emergency Support',
                style: TextStyle(fontSize: 16),
                softWrap: true,
                overflow: TextOverflow.visible,
              ),
              actions: const [
                Padding(
                  padding: EdgeInsets.only(right: 16),
                  child: Center(child: _DemoBadge()),
                ),
              ],
            ),
      body: LnuPageLayout(
        maxWidth: 1000,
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
            const _InactiveReportsNotice(),
            const SizedBox(height: 20),
            LnuSectionHeader(
              title: 'Reports',
              description: '${reports.length} reports',
            ),
            const SizedBox(height: 14),
            for (final report in reports) ...[
              _ReportCard(
                report: report,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) =>
                        _EmergencyReportDetailPage(report: report),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmergencyReportDetailPage extends StatefulWidget {
  const _EmergencyReportDetailPage({required this.report});

  final DemoEmergencyReport report;

  @override
  State<_EmergencyReportDetailPage> createState() =>
      _EmergencyReportDetailPageState();
}

class _EmergencyReportDetailPageState
    extends State<_EmergencyReportDetailPage> {
  final _followUpController = TextEditingController();
  bool _previewed = false;

  @override
  void dispose() {
    _followUpController.dispose();
    super.dispose();
  }

  void _previewFollowUp() {
    if (_followUpController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a follow-up note first.')),
      );
      return;
    }

    setState(() => _previewed = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Note added for this demo session. Nothing was sent.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final report = widget.report;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to emergency report list',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back),
        ),
        title: Text(
          MediaQuery.sizeOf(context).width >= 1000
              ? 'Emergency Support'
              : 'Report details',
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: Center(child: _DemoBadge()),
          ),
        ],
      ),
      body: LnuPageLayout(
        maxWidth: 800,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _InactiveReportsNotice(),
            const SizedBox(height: 16),
            LnuCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    report.studentName,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text('${report.id} · ${report.date}'),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Chip(
                        avatar: const Icon(Icons.category_outlined, size: 18),
                        label: Text(report.category),
                      ),
                      Chip(
                        avatar: const Icon(Icons.info_outline, size: 18),
                        label: Text(report.status),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Description',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(report.summary),
                  const Divider(height: 28),
                  Text(
                    'Follow-up notes',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    report.followUpPreview,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _followUpController,
                    minLines: 3,
                    maxLines: 5,
                    maxLength: 500,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Add a follow-up note',
                      hintText: 'Type a note...',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: _previewFollowUp,
                    icon: const Icon(Icons.note_add_outlined),
                    label: const Text('Add note'),
                  ),
                  if (_previewed) ...[
                    const SizedBox(height: 14),
                    LnuCard(child: Text(_followUpController.text.trim())),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.report, required this.onTap});

  final DemoEmergencyReport report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label:
          '${report.id}, ${report.studentName}, ${report.category}, ${report.status}. Open report details.',
      child: LnuCard(
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              backgroundColor: context.palette.primary.withValues(alpha: 0.12),
              child: Icon(
                Icons.health_and_safety_outlined,
                color: context.palette.primary,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    report.studentName,
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text('${report.category} · ${report.date}'),
                  const SizedBox(height: 6),
                  Text(
                    report.summary,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: context.palette.muted),
                  ),
                  const SizedBox(height: 8),
                  _ReportStatus(label: report.status),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: context.palette.muted),
          ],
        ),
      ),
    );
  }
}

class _ReportStatus extends StatelessWidget {
  const _ReportStatus({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3D6),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.darkMaroon,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _InactiveReportsNotice extends StatelessWidget {
  const _InactiveReportsNotice();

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
          Icon(Icons.info_outline, color: AppColors.darkMaroon),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Demo Mode: emergency reporting is inactive. Entries and notes are demo data; no report was received.',
              style: TextStyle(color: AppColors.darkText),
            ),
          ),
        ],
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
        'DEMO',
        style: TextStyle(
          color: AppColors.darkMaroon,
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
      ),
    );
  }
}
