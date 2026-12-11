import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/live/live_session.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../demo/assessment_forms_data.dart';
import '../../../../demo/student_assessment_data.dart';
import '../../../../demo/student_dashboard_data.dart';
import '../../../../shared/widgets/lnu_page_layout.dart';
import '../assessment_preview_page.dart';
import '../live_published_forms.dart';
import 'live_student_web_dashboard.dart';

/// Compact desktop dashboard: a welcome banner and the four assessments.
/// Mobile keeps its own dashboard content.
class StudentWebHome extends StatelessWidget {
  const StudentWebHome({
    super.key,
    this.mobile = false,
    this.trailing,
    this.onOpenAssessment,
    this.onOpenEvaluation,
    this.onEmergency,
  });

  /// Phone only: shows a compact Emergency Support shortcut under the welcome.
  final VoidCallback? onEmergency;

  /// Lets the phone shell track the opened page; defaults to a plain push.
  final ValueChanged<String>? onOpenAssessment;
  final ValueChanged<String>? onOpenEvaluation;

  /// Phone layout: same sections without the desktop scroll view and padding.
  final bool mobile;

  /// Extra sections shown under the evaluations on phones.
  final Widget? trailing;

  static IconData _iconFor(String id) => switch (id) {
    'interest' => Symbols.lightbulb_rounded,
    'personality' => Symbols.self_improvement_rounded,
    'aptitude' => Symbols.psychology_alt_rounded,
    _ => Symbols.emoji_events_rounded,
  };

  void _open(BuildContext context, String id) => onOpenAssessment != null
      ? onOpenAssessment!(id)
      : _openAssessment(context, id);

  void _openEval(BuildContext context, String id) => onOpenEvaluation != null
      ? onOpenEvaluation!(id)
      : _openEvaluation(context, id);

  void _openAssessment(BuildContext context, String id) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => AssessmentPreviewPage(
          assessment: StudentAssessmentDemoData.byId(id),
        ),
      ),
    );
  }

  void _openEvaluation(BuildContext context, String id) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => AssessmentPreviewPage(
          assessment: StudentAssessmentDemoData.evaluationById(id),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AssessmentFormsStore.revision,
      builder: _buildContent,
    );
  }

  Widget _buildContent(BuildContext context, Widget? _) {
    final palette = context.palette;
    if (LiveSession.isLive) {
      if (!mobile) {
        return ValueListenableBuilder(
          valueListenable: LiveSession.roster,
          builder: (context, roster, _) => roster.isEmpty
              ? const Center(
                  child: Text('Could not load your student profile.'),
                )
              : LiveStudentWebDashboard(
                  key: ValueKey(
                    '${roster.first.uid}-${roster.first.yearLevel}-${roster.first.college}',
                  ),
                  student: roster.first,
                ),
        );
      }
      final body = ValueListenableBuilder<DemoStudentProfile>(
        valueListenable: StudentDashboardDemoData.profileNotifier,
        builder: (context, profile, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.darkMaroon],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Welcome back, ${profile.firstName}',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${profile.yearLevel} · ${profile.program}',
                    style: const TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
            if (mobile && onEmergency != null) ...[
              const SizedBox(height: 12),
              _EmergencyShortcut(onTap: onEmergency!),
            ],
            const SizedBox(height: 24),
            Text(
              'Assessments and teacher evaluations',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            ValueListenableBuilder(
              valueListenable: LiveSession.roster,
              builder: (context, roster, _) => roster.isEmpty
                  ? const Text('Could not load your student profile.')
                  : LivePublishedForms(
                      key: ValueKey(
                        '${roster.first.uid}-${roster.first.yearLevel}-${roster.first.college}',
                      ),
                      yearLevel: roster.first.yearLevel,
                      department: roster.first.college,
                    ),
            ),
            if (mobile && trailing != null) ...[
              const SizedBox(height: 24),
              trailing!,
            ],
          ],
        ),
      );
      if (mobile) return body;
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 20, 32, 96),
        child: LnuPageLayout(maxWidth: 1180, child: body),
      );
    }
    final assessments = StudentDashboardDemoData.assessments;
    final evaluations = StudentDashboardDemoData.evaluations;
    final next = assessments.firstWhere(
      (item) => item.progress < 1,
      orElse: () => assessments.last,
    );
    final allDone = assessments.every((item) => item.progress >= 1);

    final body = ValueListenableBuilder<DemoStudentProfile>(
      valueListenable: StudentDashboardDemoData.profileNotifier,
      builder: (context, profile, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Hero(
              firstName: profile.firstName,
              detail: '${profile.yearLevel} · ${profile.program}',
              completed: assessments.where((item) => item.progress >= 1).length,
              total: assessments.length,
              nextLabel: allDone
                  ? 'Review assessments'
                  : '${next.progress > 0 ? 'Continue' : 'Start'} ${next.title.replaceAll(' Assessment', '')}',
              onNext: () => _open(context, next.id),
            ),
            if (mobile && onEmergency != null) ...[
              const SizedBox(height: 12),
              _EmergencyShortcut(onTap: onEmergency!),
            ],
            const SizedBox(height: 24),
            Text(
              'Assessments',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700, color: palette.text),
            ),
            const SizedBox(height: 12),
            _AssessmentList(
              items: assessments,
              iconFor: _iconFor,
              onOpen: (id) => _open(context, id),
            ),
            const SizedBox(height: 12),
            if (evaluations.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Evaluations',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: palette.text,
                ),
              ),
              const SizedBox(height: 12),
              _AssessmentList(
                items: evaluations,
                iconFor: (_) => Symbols.rate_review_rounded,
                doneLabel: 'View',
                onOpen: (id) => _openEval(context, id),
              ),
              const SizedBox(height: 12),
            ],
            if (mobile && trailing != null) ...[
              const SizedBox(height: 12),
              trailing!,
              const SizedBox(height: 20),
            ],
            Text(
              'Fictional demo data. No backend actions are performed.',
              textAlign: mobile ? TextAlign.center : null,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: palette.muted),
            ),
          ],
        );
      },
    );
    if (mobile) return body;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 20, 32, 96),
      child: LnuPageLayout(maxWidth: 1180, child: body),
    );
  }
}

class _EmergencyShortcut extends StatelessWidget {
  const _EmergencyShortcut({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      button: true,
      label: 'Emergency Support',
      child: Material(
        color: palette.primary.withValues(alpha: 0.07),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: palette.primary.withValues(alpha: 0.25)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  Icon(
                    Symbols.crisis_alert_rounded,
                    size: 22,
                    color: palette.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Emergency Support',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: palette.primary,
                      ),
                    ),
                  ),
                  Icon(
                    Symbols.chevron_right_rounded,
                    size: 22,
                    color: palette.primary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.firstName,
    required this.detail,
    required this.completed,
    required this.total,
    required this.nextLabel,
    required this.onNext,
  });

  final String firstName;
  final String detail;
  final int completed;
  final int total;
  final String nextLabel;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final ring = SizedBox(
      width: 56,
      height: 56,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(
            value: completed / total,
            strokeWidth: 5,
            backgroundColor: Colors.white.withValues(alpha: 0.25),
            valueColor: const AlwaysStoppedAnimation(Colors.white),
          ),
          Text(
            '$completed/$total',
            style: theme.textTheme.labelLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );

    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Welcome back, $firstName',
          style: theme.textTheme.titleLarge?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '$detail · $completed of $total assessments complete',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: Colors.white.withValues(alpha: 0.85),
          ),
        ),
      ],
    );

    final button = FilledButton.icon(
      onPressed: onNext,
      style: FilledButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.primary,
      ),
      icon: const Icon(Symbols.arrow_forward_rounded, size: 18),
      iconAlignment: IconAlignment.end,
      label: Text(nextLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.darkMaroon],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context).scale(1);
          if (constraints.maxWidth / scale < 640) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    ring,
                    const SizedBox(width: 16),
                    Expanded(child: text),
                  ],
                ),
                const SizedBox(height: 16),
                Align(alignment: Alignment.centerRight, child: button),
              ],
            );
          }
          // The text takes the free space, which pins the button to the far right.
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ring,
              const SizedBox(width: 16),
              Expanded(child: text),
              const SizedBox(width: 16),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 260),
                child: button,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AssessmentList extends StatelessWidget {
  const _AssessmentList({
    required this.items,
    required this.iconFor,
    required this.onOpen,
    this.doneLabel = 'View results',
  });

  final String doneLabel;
  final List<DemoAssessmentSummary> items;
  final IconData Function(String id) iconFor;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) Divider(height: 1, color: palette.border),
            _AssessmentRow(
              item: items[i],
              icon: iconFor(items[i].id),
              doneLabel: doneLabel,
              onTap: () => onOpen(items[i].id),
            ),
          ],
        ],
      ),
    );
  }
}

class _AssessmentRow extends StatelessWidget {
  const _AssessmentRow({
    required this.item,
    required this.icon,
    required this.onTap,
    this.doneLabel = 'View results',
  });

  final String doneLabel;
  final DemoAssessmentSummary item;
  final IconData icon;
  final VoidCallback onTap;

  static const _actionWidth = 148.0;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final done = item.progress >= 1;
    final started = item.progress > 0;
    final actionLabel = done
        ? doneLabel
        : item.status == 'Upcoming' || item.status == 'Closed'
        ? 'View'
        : started
        ? 'Continue'
        : 'Start';

    final iconBox = Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: palette.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, size: 22, color: palette.primary),
    );

    final titles = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: palette.text,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          item.description,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(color: palette.muted),
        ),
        if (item.deadline != null)
          Text(
            item.deadline!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(color: palette.muted),
          ),
      ],
    );

    final statusColor = done ? AppColors.success : palette.muted;
    final status = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              done ? Symbols.check_circle_rounded : Symbols.pending_rounded,
              size: 16,
              fill: done ? 1 : 0,
              color: statusColor,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                item.status,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: statusColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (started && !done) ...[
              const SizedBox(width: 6),
              Text(
                '${(item.progress * 100).round()}%',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: palette.muted,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: item.progress,
            minHeight: 6,
            backgroundColor: palette.border,
            color: done ? AppColors.success : palette.primary,
          ),
        ),
      ],
    );

    final action = SizedBox(
      width: _actionWidth,
      child: done
          ? OutlinedButton(
              onPressed: onTap,
              child: Text(
                actionLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            )
          : FilledButton(
              onPressed: onTap,
              child: Text(
                actionLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final narrow = constraints.maxWidth / scale < 720;
        final content = Padding(
          padding: EdgeInsets.symmetric(
            horizontal: narrow ? 16 : 20,
            vertical: 14,
          ),
          child: narrow
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        iconBox,
                        const SizedBox(width: 14),
                        Expanded(child: titles),
                      ],
                    ),
                    const SizedBox(height: 12),
                    status,
                    const SizedBox(height: 12),
                    Align(alignment: Alignment.centerRight, child: action),
                  ],
                )
              : Row(
                  children: [
                    iconBox,
                    const SizedBox(width: 14),
                    Expanded(flex: 5, child: titles),
                    const SizedBox(width: 24),
                    Expanded(flex: 3, child: status),
                    const SizedBox(width: 24),
                    action,
                  ],
                ),
        );
        return InkWell(onTap: onTap, canRequestFocus: false, child: content);
      },
    );
  }
}
