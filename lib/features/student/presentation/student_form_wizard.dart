import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/live/form_response_api.dart';
import '../../../core/live/philippine_time.dart';
import '../../../core/live/published_form_repository.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_page_layout.dart';

class StudentFormWizard extends StatefulWidget {
  const StudentFormWizard({
    super.key,
    required this.form,
    this.saved,
    this.preview = false,
    this.available = true,
  });

  final PublishedForm form;
  final SavedFormResponse? saved;
  final bool preview;
  final bool available;

  @override
  State<StudentFormWizard> createState() => _StudentFormWizardState();
}

class _StudentFormWizardState extends State<StudentFormWizard>
    with WidgetsBindingObserver {
  late final _answers = <String, FormResponseAnswer>{...?widget.saved?.answers};
  late final _controllers = <String, TextEditingController>{
    for (final question in widget.form.questions)
      if (question.type == PublishedQuestionType.shortAnswer ||
          question.type == PublishedQuestionType.paragraph)
        question.id: TextEditingController(
          text: _answers[question.id] is TextResponseAnswer
              ? (_answers[question.id] as TextResponseAnswer).text
              : '',
        ),
  };
  late bool _submitted = widget.saved?.submitted ?? false;
  int _page = -1;
  int _revision = 0;
  int _savedRevision = 0;
  Timer? _timer;
  Timer? _deadlineTimer;
  Future<bool>? _saveFuture;
  bool _submitting = false;
  bool _allowPop = false;
  String? _saveError;
  String? _validationError;
  Set<String> _missingIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleDeadline();
    if (_submitted) _page = widget.form.questions.length;
  }

  @override
  void didUpdateWidget(covariant StudentFormWizard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.form.deadlineAt != widget.form.deadlineAt ||
        oldWidget.form.startAt != widget.form.startAt) {
      _scheduleDeadline();
    }
    if (widget.saved?.submitted == true && !_submitted) {
      _timer?.cancel();
      _answers
        ..clear()
        ..addAll(widget.saved!.answers);
      _submitted = true;
      _page = widget.form.questions.length;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _scheduleDeadline();
      setState(() {});
    }
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _timer?.cancel();
      _deadlineTimer?.cancel();
      unawaited(_flush());
    }
  }

  bool get _open =>
      widget.preview ||
      (widget.available &&
          !DateTime.now().isBefore(widget.form.startAt) &&
          !formDeadlinePassed(widget.form.deadlineAt, DateTime.now()));

  void _scheduleDeadline() {
    _deadlineTimer?.cancel();
    if (widget.preview) return;
    final now = DateTime.now();
    final next = now.isBefore(widget.form.startAt)
        ? widget.form.startAt
        : widget.form.deadlineAt;
    if (now.isBefore(next)) {
      _deadlineTimer = Timer(next.difference(now), () {
        if (mounted) setState(_scheduleDeadline);
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _deadlineTimer?.cancel();
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _changed() {
    setState(() {
      _revision++;
      _validationError = null;
      _missingIds = {};
      _saveError = null;
    });
    if (!widget.preview) {
      _timer?.cancel();
      _timer = Timer(
        const Duration(milliseconds: 700),
        () => unawaited(_flush()),
      );
    }
  }

  Future<bool> _flush() async {
    _timer?.cancel();
    if (widget.preview || _submitted || _revision == _savedRevision) {
      return true;
    }
    if (_saveFuture != null) {
      final previous = await _saveFuture!;
      if (!previous) return false;
      return _flush();
    }
    final revision = _revision;
    final answers = Map<String, FormResponseAnswer>.of(_answers);
    Future<bool> save() async {
      try {
        await FormResponseApi.instance.save(
          formId: widget.form.id,
          versionNumber: widget.form.version,
          answers: answers,
          submit: false,
        );
        _savedRevision = revision;
        if (mounted) setState(() => _saveError = null);
        return true;
      } on FormResponseException catch (error) {
        if (mounted) setState(() => _saveError = error.message);
        return false;
      } catch (error) {
        debugPrint('Draft autosave failed: $error');
        if (mounted) {
          setState(
            () => _saveError =
                'Could not save your draft. Check your connection and retry.',
          );
        }
        return false;
      }
    }

    _saveFuture = save();
    if (mounted) setState(() {});
    final success = await _saveFuture!;
    _saveFuture = null;
    if (mounted) setState(() {});
    if (success && _revision != _savedRevision) return _flush();
    return success;
  }

  bool _answered(PublishedQuestion question) {
    final answer = _answers[question.id];
    return switch (answer) {
      TextResponseAnswer() => answer.text.trim().isNotEmpty,
      ChoiceResponseAnswer() => answer.choiceIds.isNotEmpty,
      ScaleResponseAnswer() => true,
      null => false,
    };
  }

  List<PublishedQuestion> _missingIn(PublishedSection section) => [
    for (final question in widget.form.questionsIn(section))
      if (question.required && !_answered(question)) question,
  ];

  void _next() {
    final path = widget.form.pathFor(_answers);
    final missing = _missingIn(path[_page]);
    if (missing.isNotEmpty) {
      setState(() {
        _missingIds = {for (final q in missing) q.id};
        _validationError = missing.length == 1
            ? 'Please answer the required question.'
            : 'Please answer all ${missing.length} required questions.';
      });
      return;
    }
    setState(() {
      _validationError = null;
      _missingIds = {};
      _page++;
    });
  }

  Future<void> _submit() async {
    if (_submitting || _submitted || !_open) return;
    final path = widget.form.pathFor(_answers);
    final missingSection = path.indexWhere((s) => _missingIn(s).isNotEmpty);
    if (missingSection >= 0) {
      setState(() {
        _page = missingSection;
        _missingIds = {for (final q in _missingIn(path[missingSection])) q.id};
        _validationError = 'Please answer the required questions.';
      });
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Submit response?'),
        content: Text(
          widget.preview ? 'This is a preview. No response will be saved.' : 'Your response is identified and cannot be changed after submission.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Submit'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || !_open) return;
    setState(() => _submitting = true);
    if (!await _flush() || !mounted) {
      if (mounted) setState(() => _submitting = false);
      return;
    }
    try {
      if (!widget.preview) {
        await FormResponseApi.instance.save(
          formId: widget.form.id,
          versionNumber: widget.form.version,
          answers: Map.of(_answers),
          submit: true,
        );
      }
      if (mounted) setState(() => _submitted = true);
    } on FormResponseException catch (error) {
      if (mounted) setState(() => _saveError = error.message);
    } catch (error) {
      debugPrint('Form submission failed: $error');
      if (mounted) {
        setState(
          () =>
              _saveError = 'Could not submit. Check your connection and retry.',
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _exit() async {
    if (_submitting) return;
    final saved = await _flush();
    if (!mounted) return;
    if (!saved) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Draft not saved'),
          content: const Text(
            'Your latest changes could not be saved. Stay and retry, or leave and lose these changes.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Stay'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Leave without saving'),
            ),
          ],
        ),
      );
      if (discard != true || !mounted) return;
    }
    setState(() => _allowPop = true);
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final questions = widget.form.questions;
    final path = widget.form.pathFor(_answers);
    return PopScope(
      canPop:
          _allowPop ||
          widget.preview ||
          (_revision == _savedRevision && _saveFuture == null && !_submitting),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_exit());
      },
      child: LnuPageLayout(
        maxWidth: 760,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.preview)
              const Text('Preview only · no response will be saved'),
            if (_saveError != null) ...[
              Text(
                'Could not save: $_saveError',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              TextButton(
                onPressed: _submitting ? null : () => unawaited(_flush()),
                child: const Text('Retry saving'),
              ),
            ] else if (!widget.preview && !_submitted && _revision > 0)
              Text(
                _revision == _savedRevision ? 'Draft saved' : 'Saving draft…',
              ),
            if (_submitted) ...[
              LnuCard(
                padding: _cardPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.preview
                          ? 'Preview complete'
                          : 'Response submitted',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.preview
                          ? 'No response was saved.'
                          : 'Your response has been submitted.',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ..._review(editable: false),
            ] else if (_page == -1) ...[
              LnuCard(
                padding: _cardPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // The page or shell bar already shows this title on phones.
                    if (!_compact)
                      Text(
                        widget.form.title,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    if (widget.form.description.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(widget.form.description),
                    ],
                    if (widget.form.instructions.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(widget.form.instructions),
                    ],
                    if (widget.form.teacher != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        '${widget.form.teacher!.teacherName} · ${widget.form.teacher!.subjectName}',
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      widget.preview
                          ? '${questions.length} questions · Deadline is set when published'
                          : '${questions.length} questions · Deadline ${formatManilaDateTime(widget.form.deadlineAt)}',
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _open ? () => setState(() => _page = 0) : null,
                      child: Text(
                        !_open
                            ? (!widget.available
                                  ? 'Form unavailable'
                                  : formDeadlinePassed(
                                      widget.form.deadlineAt,
                                      DateTime.now(),
                                    )
                                  ? 'Submission Closed – Deadline has passed'
                                  : 'Not open yet')
                            : widget.saved == null
                            ? 'Start'
                            : 'Continue',
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (!_open) ...[
              Text(
                !widget.available
                    ? 'This form is unavailable or has changed. Your unsaved answers remain on this screen.'
                    : formDeadlinePassed(widget.form.deadlineAt, DateTime.now())
                    ? 'Submission Closed – Deadline has passed'
                    : 'This form is not open yet.',
              ),
              const SizedBox(height: 12),
              ..._review(editable: false),
            ] else if (_page < path.length) ...[
              Text(
                'Section ${_page + 1} of ${path.length}',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                minHeight: 8,
                borderRadius: BorderRadius.circular(8),
                value: (_page + 1) / path.length,
              ),
              const SizedBox(height: 16),
              if (path[_page].title.isNotEmpty ||
                  path[_page].description.isNotEmpty)
                LnuCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (path[_page].title.isNotEmpty)
                        Text(
                          path[_page].title,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      if (path[_page].description.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(path[_page].description),
                      ],
                    ],
                  ),
                ),
              for (final question in widget.form.questionsIn(path[_page])) ...[
                const SizedBox(height: 12),
                _question(question),
              ],
              if (_validationError != null) ...[
                const SizedBox(height: 12),
                Text(
                  _validationError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: () => setState(() {
                      _missingIds = {};
                      _validationError = null;
                      _page = _page == 0 ? -1 : _page - 1;
                    }),
                    child: const Text('Previous'),
                  ),
                  FilledButton(
                    onPressed: _next,
                    child: Text(
                      _page == path.length - 1 ? 'Review answers' : 'Next',
                    ),
                  ),
                ],
              ),
            ] else ...[
              Text(
                'Review answers',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              ..._review(editable: !_submitting),
              Wrap(
                spacing: 12,
                children: [
                  OutlinedButton(
                    onPressed: _submitting
                        ? null
                        : () => setState(() => _page = path.length - 1),
                    child: const Text('Previous'),
                  ),
                  FilledButton(
                    onPressed: _submitting ? null : _submit,
                    child: Text(_submitting ? 'Submitting…' : 'Submit'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _review({required bool editable}) {
    final path = widget.form.pathFor(_answers);
    var number = 0;
    return [
      for (var s = 0; s < path.length; s++) ...[
        if (path[s].title.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              path[s].title,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        for (final question in widget.form.questionsIn(path[s])) ...[
          LnuCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${++number}. ${question.prompt}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                SelectableText(_answerText(question)),
                if (editable)
                  TextButton(
                    onPressed: () => setState(() => _page = s),
                    child: const Text('Edit answer'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    ];
  }

  String _answerText(PublishedQuestion question) {
    final answer = _answers[question.id];
    if (answer is TextResponseAnswer) return answer.text;
    if (answer is ScaleResponseAnswer) return '${answer.value}';
    if (answer is ChoiceResponseAnswer) {
      return answer.choiceIds
          .map(
            (id) =>
                question.choices.where((c) => c.id == id).firstOrNull?.label ??
                'Unknown choice ($id)',
          )
          .join(', ');
    }
    return 'No answer';
  }

  /// Phones use tighter card padding and one type step smaller headings so a
  /// question fits without looking zoomed in.
  bool get _compact => MediaQuery.sizeOf(context).width < 700;

  EdgeInsets get _cardPadding => EdgeInsets.all(_compact ? 16 : 20);

  Widget _question(PublishedQuestion question) {
    final answer = _answers[question.id];
    final ids = answer is ChoiceResponseAnswer ? answer.choiceIds : <String>[];
    void choose(List<String> value) {
      if (value.isEmpty) {
        _answers.remove(question.id);
      } else {
        _answers[question.id] = ChoiceResponseAnswer(value);
      }
      _changed();
    }

    final textTheme = Theme.of(context).textTheme;
    return LnuCard(
      padding: _cardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${question.prompt}${question.required ? ' *' : ''}',
            style: _compact ? textTheme.titleMedium : textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          if (_missingIds.contains(question.id))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'This question is required.',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (question.type == PublishedQuestionType.dropdown)
            DropdownButtonFormField<String>(
              initialValue: ids.firstOrNull,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Select an answer'),
              items: [
                for (final choice in question.choices)
                  DropdownMenuItem(value: choice.id, child: Text(choice.label)),
              ],
              onChanged: (value) => choose(value == null ? [] : [value]),
            )
          else if (question.type == PublishedQuestionType.multipleChoice)
            RadioGroup<String>(
              groupValue: ids.firstOrNull,
              onChanged: (value) => choose(value == null ? [] : [value]),
              child: Column(
                children: [
                  for (final choice in question.choices)
                    RadioListTile<String>(
                      contentPadding: EdgeInsets.zero,
                      title: Text(choice.label),
                      value: choice.id,
                    ),
                ],
              ),
            )
          else if (question.type == PublishedQuestionType.checkboxes)
            for (final choice in question.choices)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(choice.label),
                value: ids.contains(choice.id),
                onChanged: (checked) {
                  final current = _answers[question.id];
                  final selected =
                      question.type == PublishedQuestionType.checkboxes &&
                          current is ChoiceResponseAnswer
                      ? current.choiceIds.toSet()
                      : <String>{};
                  if (checked == true) {
                    selected.add(choice.id);
                  } else {
                    selected.remove(choice.id);
                  }
                  choose(selected.toList());
                },
              )
          else if (question.type == PublishedQuestionType.linearScale)
            Wrap(
              spacing: 8,
              children: [
                for (
                  var value = question.scaleMin!;
                  value <= question.scaleMax!;
                  value++
                )
                  ChoiceChip(
                    label: Text('$value'),
                    selected:
                        answer is ScaleResponseAnswer && answer.value == value,
                    onSelected: (_) {
                      _answers[question.id] = ScaleResponseAnswer(value);
                      _changed();
                    },
                  ),
              ],
            )
          else
            TextField(
              controller: _controllers[question.id],
              maxLength: 5000,
              maxLines: question.type == PublishedQuestionType.paragraph
                  ? 4
                  : 1,
              onChanged: (value) {
                if (value.trim().isEmpty) {
                  _answers.remove(question.id);
                } else {
                  _answers[question.id] = TextResponseAnswer(value);
                }
                _changed();
              },
            ),
        ],
      ),
    );
  }
}
