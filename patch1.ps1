$f = 'lib\demo\assessment_forms_data.dart'
$script:t = (Get-Content $f -Raw).Replace("`r`n", "`n")
function Swap($a, $b) {
  if (-not $script:t.Contains($a)) { Write-Host "MISSING: $($a.Substring(0, [Math]::Min(60, $a.Length)))" }
  $script:t = $script:t.Replace($a, $b)
}

Swap "    this.eligibleYears = const [],`n    this.anonymous = false,`n  });" @'
    this.eligibleYears = const [],
    this.anonymous = false,
    this.startAt,
    this.deadlineAt,
    this.timeZone = 'Asia/Manila',
  });
'@.TrimEnd()

Swap "  final bool anonymous;`n`n  String get instructorName" @'
  final bool anonymous;

  /// Submission window as UTC instants. Shown in Philippine Standard Time.
  final DateTime? startAt;
  final DateTime? deadlineAt;
  final String timeZone;

  EvaluationAvailability availabilityAt(DateTime now) {
    final start = startAt;
    final end = deadlineAt;
    if (start != null && now.isBefore(start)) {
      return EvaluationAvailability.upcoming;
    }
    if (end != null && now.isAfter(end)) return EvaluationAvailability.closed;
    return EvaluationAvailability.open;
  }

  String get instructorName
'@.TrimEnd()

Swap "/// Instructor and respondent settings of a Teacher Evaluation version." @'
enum EvaluationAvailability {
  upcoming('Upcoming'),
  open('Open'),
  closed('Closed');

  const EvaluationAvailability(this.label);
  final String label;
}

/// Formats a UTC instant in Philippine Standard Time (UTC+8).
String formatPst(DateTime? value) {
  if (value == null) return 'Not set';
  final t = value.toUtc().add(const Duration(hours: 8));
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute.toString().padLeft(2, '0');
  final ampm = t.hour < 12 ? 'AM' : 'PM';
  return '${months[t.month - 1]} ${t.day}, ${t.year} · $h:$m $ampm PST';
}

/// Instructor and respondent settings of a Teacher Evaluation version.
'@.TrimEnd()

Swap "  draft('Draft'),`n  published('Published'),`n  unpublished('Unpublished');" "  draft('Draft'),`n  published('Published'),`n  archived('Archived');"
Swap "    this.visible = true,`n    this.kind" "    this.visible = true,`n    this.archived = false,`n    this.kind"
Swap "  bool visible;`n" @'
  bool visible;

  /// Archived forms leave active lists and student availability but keep every
  /// version and submission.
  bool archived;

  /// Whether students may currently see the latest published version.
  bool get isStudentVisible => !archived && visible && current != null;

'@
Swap "    if (versions.isEmpty) return AssessmentFormStatus.draft;`n    return visible`n        ? AssessmentFormStatus.published`n        : AssessmentFormStatus.unpublished;" "    if (archived) return AssessmentFormStatus.archived;`n    if (versions.isEmpty || !visible) return AssessmentFormStatus.draft;`n    return AssessmentFormStatus.published;"
Swap "      if (form.kind == FormKind.assessment &&`n          form.current != null &&`n          form.visible)`n        form," "      if (form.kind == FormKind.assessment && form.isStudentVisible) form,"
Swap "      if (form.kind == FormKind.evaluation &&`n          form.current != null &&`n          form.visible &&`n" "      if (form.kind == FormKind.evaluation &&`n          form.isStudentVisible &&`n"
Swap "          form.visible && (details?.allows(student.yearLevel) ?? true);" "          form.isStudentVisible && (details?.allows(student.yearLevel) ?? true);"
Swap "      if (!form.visible && submission == null) continue;" "      if (!form.isStudentVisible && submission == null) continue;"
Swap "  static final revision" "  /// Clock used for evaluation windows. Tests replace it.`n  static DateTime Function() clock = DateTime.now;`n`n  static final revision"
Swap "    _idCounter = 0;`n    _forms" "    _idCounter = 0;`n    clock = DateTime.now;`n    _forms"

# duplicate: (Copy), copy schedule too
Swap "'`${latest.title} (copy)'" "'`${latest.title} (Copy)'"

# create/duplicate stay Draft already. Archive/restore/delete rules.
Swap @'
  static bool canDelete(String formId) =>
      !_submissions.any((s) => s.assessmentId == formId);
'@.TrimEnd() @'
  static bool canDelete(String formId) {
    final form = formById(formId);
    if (form == null || form.status == AssessmentFormStatus.published) {
      return false;
    }
    return !_submissions.any((s) => s.assessmentId == formId) &&
        !_completions.any((c) => c.endsWith('|$formId'));
  }

  /// Removes the form from active lists and student availability. Versions
  /// and submissions are kept.
  static void archiveForm(String formId) {
    final form = formById(formId);
    if (form == null) return;
    form.archived = true;
    _changed();
  }

  /// Restores an archived form as a Draft. It must be published again before
  /// students can see it.
  static void restoreForm(String formId) {
    final form = formById(formId);
    if (form == null || !form.archived) return;
    form.archived = false;
    form.visible = false;
    _changed();
  }
'@.TrimEnd()

# validation of schedule
Swap "        problems.add(`n          'Instructor information is missing: `${missing.join(', ')}.',`n        );`n      }" @'
        problems.add(
          'Instructor information is missing: ${missing.join(', ')}.',
        );
      }
      final start = eval.startAt;
      final end = eval.deadlineAt;
      if (start == null || end == null) {
        problems.add('Set the start and deadline date and time.');
      } else if (!end.isAfter(start)) {
        problems.add('The deadline must be later than the start.');
      }
'@.TrimEnd()

# server-side-style enforcement in submit
Swap "    if (hasCompleted(studentId, assessmentId)) return null;`n" "    final window = version.evaluation?.availabilityAt(clock());`n    if (window != null && window != EvaluationAvailability.open) return null;`n    if (hasCompleted(studentId, assessmentId)) return null;`n"
Swap "    final now = DateTime.now();`n    final submission = AssessmentSubmission(" "    final now = clock();`n    final submission = AssessmentSubmission("

# seeds get schedules
Swap "            evaluation: const EvaluationDetails(`n              lastName: 'Dela Cruz'," "            evaluation: EvaluationDetails(`n              startAt: clock().subtract(const Duration(days: 30)),`n              deadlineAt: clock().add(const Duration(days: 60)),`n              lastName: 'Dela Cruz',"
Swap "            evaluation: const EvaluationDetails(`n              lastName: 'Reyes'," "            evaluation: EvaluationDetails(`n              startAt: clock().subtract(const Duration(days: 14)),`n              deadlineAt: clock().add(const Duration(days: 45)),`n              lastName: 'Reyes',"

Set-Content $f $script:t -NoNewline
