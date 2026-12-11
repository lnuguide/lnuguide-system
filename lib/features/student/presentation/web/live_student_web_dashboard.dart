import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/live/published_form_repository.dart';
import '../../../../core/live/philippine_time.dart';
import '../../../../core/live/student_repository.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../demo/student_dashboard_data.dart';
import '../../../../shared/widgets/lnu_card.dart';
import '../../../../shared/widgets/lnu_page_layout.dart';
import '../live_published_forms.dart';
import '../student_profile_page.dart';

class LiveStudentWebDashboard extends StatefulWidget {
  const LiveStudentWebDashboard({
    super.key,
    required this.student,
    this.mobile = false,
  });
  final StudentRecord student;
  final bool mobile;

  @override
  State<LiveStudentWebDashboard> createState() =>
      _LiveStudentWebDashboardState();
}

class _FormState {
  _FormState(this.form);
  PublishedForm form;
  SavedFormResponse? response;
  bool loaded = false;
  Object? error;
  StreamSubscription<SavedFormResponse?>? subscription;
}

class _LiveStudentWebDashboardState extends State<LiveStudentWebDashboard> {
  final _repository = PublishedFormRepository.instance;
  final _forms = <String, _FormState>{};
  final _subscriptions = <StreamSubscription<List<PublishedForm>>>[];
  final _loadedKinds = <PublishedFormKind>{};
  final _errors = <PublishedFormKind, Object>{};
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    for (final kind in PublishedFormKind.values) {
      _subscriptions.add(
        _repository
            .watchPublished(
              kind: kind,
              yearLevel: widget.student.yearLevel,
              department: widget.student.college,
            )
            .listen(
              (forms) {
                if (!mounted) return;
                setState(() {
                  _loadedKinds.add(kind);
                  _errors.remove(kind);
                  final ids = forms.map((form) => form.id).toSet();
                  for (final id in _forms.keys.toList()) {
                    if (_forms[id]!.form.kind == kind && !ids.contains(id)) {
                      _forms.remove(id)!.subscription?.cancel();
                    }
                  }
                  for (final form in forms) {
                    final previous = _forms[form.id];
                    if (previous != null &&
                        previous.form.version == form.version) {
                      previous.form = form;
                      continue;
                    }
                    previous?.subscription?.cancel();
                    final state = _FormState(form);
                    _forms[form.id] = state;
                    state.subscription = _repository
                        .watchOwnResponse(
                          formId: form.id,
                          version: form.version,
                          uid: widget.student.uid,
                        )
                        .listen(
                          (response) {
                            if (!mounted || _forms[form.id] != state) return;
                            setState(() {
                              state.response = response;
                              state.loaded = true;
                              state.error = null;
                            });
                          },
                          onError: (Object error) {
                            debugPrint(
                              'Could not load response status for ${form.id}: $error',
                            );
                            if (!mounted || _forms[form.id] != state) return;
                            setState(() {
                              state.loaded = false;
                              state.error = error;
                            });
                          },
                        );
                  }
                });
              },
              onError: (Object error) {
                debugPrint('Could not load ${kind.name} forms: $error');
                if (mounted) setState(() => _errors[kind] = error);
              },
            ),
      );
    }
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    for (final state in _forms.values) {
      state.subscription?.cancel();
    }
    super.dispose();
  }

  bool _isOpen(PublishedForm form, DateTime now) =>
      !now.isBefore(form.startAt) && !formDeadlinePassed(form.deadlineAt, now);

  void _open(_FormState state) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => LiveFormPage(form: state.form)),
  );

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final assessments =
        _forms.values
            .where((state) => state.form.kind == PublishedFormKind.assessment)
            .toList()
          ..sort((a, b) => a.form.title.compareTo(b.form.title));
    final evaluations =
        _forms.values
            .where((state) => state.form.kind == PublishedFormKind.evaluation)
            .toList()
          ..sort((a, b) => a.form.title.compareTo(b.form.title));
    final ready =
        _loadedKinds.length == PublishedFormKind.values.length &&
        _errors.isEmpty &&
        _forms.values.every((state) => state.loaded && state.error == null);
    final pending =
        _forms.values
            .where(
              (state) =>
                  state.loaded &&
                  state.error == null &&
                  state.response?.submitted != true &&
                  _isOpen(state.form, now),
            )
            .toList()
          ..sort((a, b) {
            final byProgress = (a.response == null ? 1 : 0).compareTo(
              b.response == null ? 1 : 0,
            );
            return byProgress != 0
                ? byProgress
                : a.form.deadlineAt.compareTo(b.form.deadlineAt);
          });
    bool kindReady(PublishedFormKind kind, List<_FormState> list) =>
        _loadedKinds.contains(kind) &&
        !_errors.containsKey(kind) &&
        list.every((state) => state.loaded && state.error == null);
    final assessmentsReady = kindReady(
      PublishedFormKind.assessment,
      assessments,
    );
    final evaluationsReady = kindReady(
      PublishedFormKind.evaluation,
      evaluations,
    );
    return LnuPageLayout(
      maxWidth: 1260,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Welcome(student: widget.student, mobile: widget.mobile),
          const SizedBox(height: 24),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide =
                  constraints.maxWidth >= 820 ||
                  (widget.mobile &&
                      constraints.maxWidth >= 330 &&
                      MediaQuery.textScalerOf(context).scale(1) <= 1.15);
              final next = _NextStep(
                state: ready && pending.isNotEmpty ? pending.first : null,
                ready: ready,
                hasError:
                    _errors.isNotEmpty ||
                    _forms.values.any((state) => state.error != null),
                onOpen: _open,
              );
              final progress = _Progress(
                title: 'Student Assessments Progress',
                noun: 'assessment',
                states: assessments,
                ready: assessmentsReady,
                hasError:
                    _errors.containsKey(PublishedFormKind.assessment) ||
                    assessments.any((state) => state.error != null),
              );
              final evalProgress = _Progress(
                title: 'Teacher Evaluations Progress',
                noun: 'evaluation',
                states: evaluations,
                ready: evaluationsReady,
                hasError:
                    _errors.containsKey(PublishedFormKind.evaluation) ||
                    evaluations.any((state) => state.error != null),
              );
              if (!wide) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    next,
                    const SizedBox(height: 16),
                    progress,
                    const SizedBox(height: 16),
                    evalProgress,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  next,
                  const SizedBox(height: 16),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: progress),
                        const SizedBox(width: 16),
                        Expanded(child: evalProgress),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 28),
          _FormSection(
            title: 'My Assessments',
            subtitle: 'Assessments assigned to your year level',
            kind: PublishedFormKind.assessment,
            states: assessments,
            loading: !_loadedKinds.contains(PublishedFormKind.assessment),
            error: _errors.containsKey(PublishedFormKind.assessment),
            now: now,
            onOpen: _open,
            mobile: widget.mobile,
          ),
          const SizedBox(height: 28),
          _FormSection(
            title: 'Teacher Evaluations',
            subtitle: 'Share feedback on your assigned classes',
            kind: PublishedFormKind.evaluation,
            states: evaluations,
            loading: !_loadedKinds.contains(PublishedFormKind.evaluation),
            error: _errors.containsKey(PublishedFormKind.evaluation),
            now: now,
            onOpen: _open,
            mobile: widget.mobile,
          ),
        ],
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome({required this.student, required this.mobile});
  final StudentRecord student;
  final bool mobile;
  @override
  Widget build(BuildContext context) {
    final profile = DemoStudentProfile(
      firstName: student.fullName.trim().split(RegExp(r'\s+')).first,
      fullName: student.fullName,
      program: student.program,
      yearLevel: student.yearLabel,
      studentId: student.studentId,
      email: student.email,
      contactNumber: student.contactNumber,
      homeAddress: student.homeAddress,
      dateOfBirth: student.dateOfBirth,
    );
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [AppColors.darkMaroon, AppColors.primary],
        ),
      ),
      child: Row(
        children: [
          if (!mobile) ...[
            StudentAvatar(profile: profile, radius: 32),
            const SizedBox(width: 18),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!mobile) ...[
                  Text(
                    'YOUR GUIDANCE JOURNEY',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Colors.white70,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                ],
                Text(
                  'Welcome back, ${mobile ? profile.firstName : student.fullName}',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${student.yearLabel} · ${student.program}',
                  style: const TextStyle(color: Colors.white),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NextStep extends StatelessWidget {
  const _NextStep({
    required this.state,
    required this.ready,
    required this.hasError,
    required this.onOpen,
  });
  final _FormState? state;
  final bool ready;
  final bool hasError;
  final ValueChanged<_FormState> onOpen;
  @override
  Widget build(BuildContext context) {
    final state = this.state;
    return LnuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heading(context, Icons.auto_awesome_outlined, "Today's Next Step"),
          const SizedBox(height: 16),
          if (!ready)
            Text(
              hasError
                  ? 'Could not load your next step. Reopen the dashboard to retry.'
                  : 'Loading your next step…',
            )
          else if (state == null)
            const Text(
              'No open assessments or evaluations need your attention right now.',
            )
          else ...[
            Text(
              state.form.kind == PublishedFormKind.assessment
                  ? 'ASSESSMENT'
                  : 'TEACHER EVALUATION',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: context.palette.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              state.form.title,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              '${state.response == null ? 'Not started' : 'In progress'} · Due ${_date(state.form.deadlineAt)}',
              style: TextStyle(color: context.palette.muted),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => onOpen(state),
              icon: const Icon(Icons.arrow_forward_rounded),
              label: Text(state.response == null ? 'Start' : 'Continue'),
            ),
          ],
        ],
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({
    required this.title,
    required this.noun,
    required this.states,
    required this.ready,
    required this.hasError,
  });
  final String title;
  final String noun;
  final List<_FormState> states;
  final bool ready;
  final bool hasError;
  @override
  Widget build(BuildContext context) {
    final completed = states.where((s) => s.response?.submitted == true).length;
    final inProgress = states
        .where((s) => s.response != null && !s.response!.submitted)
        .length;
    final notStarted = states.length - completed - inProgress;
    return LnuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heading(context, Icons.donut_large_rounded, title),
          const SizedBox(height: 16),
          if (!ready)
            Text(
              hasError
                  ? 'Could not load $noun progress. Reopen the dashboard to retry.'
                  : 'Loading $noun progress…',
            )
          else if (states.isEmpty)
            Text(
              'No $noun${noun.endsWith('s') ? '' : 's'} are assigned to you yet.',
              style: TextStyle(color: context.palette.muted),
            )
          else ...[
            Text(
              '$completed of ${states.length} completed',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                minHeight: 8,
                value: states.isEmpty ? 0 : completed / states.length,
              ),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 22,
              runSpacing: 12,
              children: [
                _stat(context, completed, 'Completed'),
                _stat(context, inProgress, 'In progress'),
                _stat(context, notStarted, 'Not started'),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

Widget _stat(BuildContext context, int count, String label) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  mainAxisSize: MainAxisSize.min,
  children: [
    Text(
      '$count',
      style: Theme.of(context).textTheme.titleLarge
          ?.copyWith(fontWeight: FontWeight.w700),
    ),
    Text(
      label,
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: context.palette.muted),
    ),
  ],
);

Widget _heading(BuildContext context, IconData icon, String title) => Row(
  children: [
    Icon(icon, color: context.palette.primary, size: 22),
    const SizedBox(width: 10),
    Expanded(
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
    ),
  ],
);

String _date(DateTime date) => formatManilaDateTime(date);

class _FormSection extends StatelessWidget {
  const _FormSection({
    required this.title,
    required this.subtitle,
    required this.kind,
    required this.states,
    required this.loading,
    required this.error,
    required this.now,
    required this.onOpen,
    required this.mobile,
  });
  final String title;
  final String subtitle;
  final PublishedFormKind kind;
  final List<_FormState> states;
  final bool loading;
  final bool error;
  final DateTime now;
  final ValueChanged<_FormState> onOpen;
  final bool mobile;

  Widget _content(BuildContext context) {
    if (error) {
      return const LnuCard(
        child: Text(
          'Could not load assigned forms. Reopen the dashboard to retry.',
        ),
      );
    }
    if (loading) return const Center(child: CircularProgressIndicator());
    if (states.isEmpty) {
      return LnuCard(
        child: Text(
          mobile
              ? 'No forms assigned to you yet.'
              : 'No forms assigned to your year level.',
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 800 ? 2 : 1;
        final width = (constraints.maxWidth - (columns - 1) * 16) / columns;
        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            for (final state in states)
              SizedBox(
                width: width,
                child: _FormCard(state: state, now: now, onOpen: onOpen),
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: mobile ? context.palette.primary : null,
        ),
      ),
      if (mobile) ...[
        const SizedBox(height: 12),
        Card(
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            leading: CircleAvatar(
              backgroundColor: context.palette.primary.withValues(alpha: .1),
              child: Icon(
                kind == PublishedFormKind.assessment
                    ? Icons.assignment_outlined
                    : Icons.rate_review_outlined,
                color: context.palette.primary,
              ),
            ),
            title: Text(
              kind == PublishedFormKind.assessment
                  ? 'Assessments'
                  : 'Teacher Evaluations',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              kind == PublishedFormKind.assessment
                  ? 'View and take your assigned assessments.'
                  : 'Answer your assigned teacher evaluations.',
            ),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            children: [_content(context)],
          ),
        ),
      ] else ...[
        const SizedBox(height: 4),
        Text(subtitle, style: TextStyle(color: context.palette.muted)),
        const SizedBox(height: 14),
        _content(context),
      ],
    ],
  );
}

class _FormCard extends StatelessWidget {
  const _FormCard({
    required this.state,
    required this.now,
    required this.onOpen,
  });
  final _FormState state;
  final DateTime now;
  final ValueChanged<_FormState> onOpen;
  @override
  Widget build(BuildContext context) {
    final form = state.form;
    final submitted = state.response?.submitted == true;
    final open =
        !now.isBefore(form.startAt) &&
        !formDeadlinePassed(form.deadlineAt, now);
    final enabled = state.loaded && state.error == null && (submitted || open);
    final status = state.error != null
        ? 'Status unavailable'
        : !state.loaded
        ? 'Loading status…'
        : submitted
        ? 'Completed'
        : formDeadlinePassed(form.deadlineAt, now)
        ? 'Closed'
        : state.response != null
        ? 'In progress'
        : 'Not started';
    final action = submitted
        ? 'View Submission'
        : !open
        ? (formDeadlinePassed(form.deadlineAt, now)
              ? 'Submission Closed – Deadline has passed'
              : 'Not open yet')
        : state.response != null
        ? 'Continue'
        : 'Start';
    return LnuCard(
      onTap: enabled ? () => onOpen(state) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: context.palette.primary.withValues(alpha: .08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  form.kind == PublishedFormKind.assessment
                      ? Icons.assignment_outlined
                      : Icons.rate_review_outlined,
                  color: context.palette.primary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      form.title,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    if (form.teacher != null)
                      Text(
                        '${form.teacher!.teacherName} · ${form.teacher!.subjectName}',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: context.palette.muted),
                      ),
                    Text(
                      '${form.questions.length} questions · Due ${_date(form.deadlineAt)}',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: context.palette.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.arrow_forward_rounded,
                color: enabled
                    ? context.palette.primary
                    : context.palette.muted,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: submitted
                      ? AppColors.success.withValues(alpha: .10)
                      : context.palette.background,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  status,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: submitted ? AppColors.success : context.palette.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (state.error == null && state.loaded)
                TextButton(
                  onPressed: enabled ? () => onOpen(state) : null,
                  child: Text(action),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
