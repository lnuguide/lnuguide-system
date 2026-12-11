import 'package:flutter/material.dart';

import 'assessment_forms_data.dart';

/// Student-facing view of one question. Built from the published version in
/// [AssessmentFormsStore], so any configurable question type reaches students.
class DemoAssessmentQuestion {
  const DemoAssessmentQuestion({
    required this.prompt,
    required this.options,
    this.id = '',
    this.type = FormQuestionType.multipleChoice,
    this.required = false,
    this.scaleMin = 1,
    this.scaleMax = 5,
    this.scaleMinLabel = '',
    this.scaleMaxLabel = '',
  });

  final String id;
  final String prompt;
  final List<String> options;
  final FormQuestionType type;
  final bool required;
  final int scaleMin;
  final int scaleMax;
  final String scaleMinLabel;
  final String scaleMaxLabel;
}

class DemoAssessmentDefinition {
  const DemoAssessmentDefinition({
    required this.id,
    required this.title,
    required this.overview,
    required this.instructions,
    required this.icon,
    required this.questions,
    required this.sampleResult,
    this.versionNumber = 1,
    this.evaluation,
  });

  final EvaluationDetails? evaluation;
  final int versionNumber;
  final String id;
  final String title;
  final String overview;
  final String instructions;
  final IconData icon;
  final List<DemoAssessmentQuestion> questions;
  final String sampleResult;
}

List<DemoAssessmentQuestion> _buildQuestions(
  List<String> prompts,
  List<String> options,
) {
  return List.unmodifiable(
    prompts.map(
      (prompt) => DemoAssessmentQuestion(
        prompt: prompt,
        options: List.unmodifiable(options),
      ),
    ),
  );
}

abstract final class StudentAssessmentDemoData {
  static const _interestOptions = [
    'Not interested',
    'A little interested',
    'Interested',
    'Very interested',
  ];

  static const _reflectionOptions = [
    'Rarely',
    'Sometimes',
    'Often',
    'Almost always',
  ];

  static const _aptitudeOptions = [
    'I would like more practice',
    'A little confident',
    'Fairly confident',
    'Very confident',
  ];

  static const _achievementOptions = [
    'Strongly disagree',
    'Disagree',
    'Agree',
    'Strongly agree',
  ];

  /// Published assessments students can open, in builder order.
  static List<DemoAssessmentDefinition> get assessments => [
    for (final form in AssessmentFormsStore.studentVisibleForms)
      fromVersion(form.id, form.icon, form.current!),
  ];

  static DemoAssessmentDefinition fromVersion(
    String id,
    IconData icon,
    AssessmentVersion version,
  ) {
    return DemoAssessmentDefinition(
      id: id,
      title: version.title,
      overview: version.description,
      instructions: version.instructions,
      icon: icon,
      versionNumber: version.number,
      evaluation: version.evaluation,
      sampleResult: version.resultNote,
      questions: [
        for (final q in version.questions)
          DemoAssessmentQuestion(
            id: q.id,
            prompt: q.prompt,
            options: [for (final c in q.choices) c.label],
            type: q.type,
            required: q.required,
            scaleMin: q.scaleMin,
            scaleMax: q.scaleMax,
            scaleMinLabel: q.scaleMinLabel,
            scaleMaxLabel: q.scaleMaxLabel,
          ),
      ],
    );
  }

  /// Original four modules, used only to seed [AssessmentFormsStore].
  static final seedAssessments = [
    DemoAssessmentDefinition(
      id: 'interest',
      title: 'Student Interest Assessment',
      overview: 'A sample activity for reflecting on subjects, activities, and tasks you may enjoy exploring.',
      instructions: 'Choose the response that best reflects your current interests. There are no right or wrong answers. You can review or change your answers before finishing.',
      icon: Icons.lightbulb_outline,
      questions: _buildQuestions(const [
        'How interested are you in exploring how people learn and think?',
        'How interested are you in helping organize a group activity?',
        'How interested are you in creating a poster, story, or presentation?',
        'How interested are you in solving a practical everyday problem?',
        'How interested are you in learning about plants, animals, or the environment?',
        'How interested are you in working with numbers or simple data?',
        'How interested are you in learning a new language or culture?',
        'How interested are you in building or repairing something?',
        'How interested are you in supporting a community activity?',
        'How interested are you in exploring a topic you have not studied before?',
      ], _interestOptions),
      sampleResult: 'Your sample interest activity is complete. This screen does not score responses, rank interests, or recommend a course or career.',
    ),
    DemoAssessmentDefinition(
      id: 'personality',
      title: 'Personality Self-Reflection Assessment',
      overview: 'A guided sample reflection on everyday study habits and personal preferences.',
      instructions: 'Think about your recent experiences and choose the response that feels closest. This is a private reflection UI demonstration, not a diagnosis or personality test.',
      icon: Icons.self_improvement_outlined,
      questions: _buildQuestions(const [
        'I make a simple plan before beginning a large school task.',
        'I ask questions when I need more information.',
        'I make time to listen when classmates share ideas.',
        'I can adjust my plan when a task changes.',
        'I pause to think about what I learned after an activity.',
        'I find a way to begin when a task feels challenging.',
        'I share my ideas during group discussions.',
        'I notice when I need a short break while studying.',
        'I ask someone I trust for support when I need it.',
        'I recognize the effort I put into completing a task.',
      ], _reflectionOptions),
      sampleResult: 'Your sample self-reflection is complete. Responses are not interpreted as psychological traits, diagnoses, or validated results.',
    ),
    DemoAssessmentDefinition(
      id: 'aptitude',
      title: 'Aptitude Assessment',
      overview: 'A sample set of learning and problem-solving practice prompts for exploring the assessment interface.',
      instructions: 'Read each sample prompt and select how confident you feel about trying that kind of task. This demonstration does not test ability, calculate a score, or compare you with others.',
      icon: Icons.psychology_alt_outlined,
      questions: _buildQuestions(const [
        'How confident would you feel finding the next item in a simple number pattern?',
        'How confident would you feel comparing information in a small table?',
        'How confident would you feel explaining the steps you used to solve a problem?',
        'How confident would you feel following a sequence of written instructions?',
        'How confident would you feel identifying similarities between two ideas?',
        'How confident would you feel estimating an amount before calculating it?',
        'How confident would you feel organizing details into categories?',
        'How confident would you feel recognizing a repeated shape pattern?',
        'How confident would you feel summarizing the main point of a short passage?',
        'How confident would you feel trying a new kind of classroom problem?',
      ], _aptitudeOptions),
      sampleResult: 'Your sample practice activity is complete. No aptitude score, ability label, prediction, or placement recommendation is generated.',
    ),
    DemoAssessmentDefinition(
      id: 'achievement',
      title: 'Achievement Assessment',
      overview: 'A sample reflection on learning experiences, goals, and accomplishments.',
      instructions: 'Choose how much you agree with each sample statement based on your own experience. Your answers are for previewing this interface only.',
      icon: Icons.emoji_events_outlined,
      questions: _buildQuestions(const [
        'I can name a learning goal I have worked toward this term.',
        'I can describe a school task I completed with care.',
        'I have learned something useful from feedback.',
        'I can identify a subject or skill I would like to keep improving.',
        'I can recognize steps I took to finish a challenging assignment.',
        'I have tried a different approach when my first plan did not work.',
        'I can describe a recent learning experience I feel good about.',
        'I can identify a resource that helps me study.',
        'I make time to check my progress toward a learning goal.',
        'I can choose one small next step for my learning.',
      ], _achievementOptions),
      sampleResult: 'Your sample achievement reflection is complete. This preview does not evaluate academic performance or provide validated interpretations.',
    ),
  ];

  /// Published, student-visible evaluations for one year level.
  static List<DemoAssessmentDefinition> evaluationsFor(String yearLevel) => [
    for (final form in AssessmentFormsStore.evaluationsFor(yearLevel))
      fromVersion(form.id, form.icon, form.current!),
  ];

  static DemoAssessmentDefinition byId(String id) {
    return assessments.firstWhere((assessment) => assessment.id == id);
  }

  /// Opens a published evaluation, or throws if it is not student-visible.
  static DemoAssessmentDefinition evaluationById(String id) {
    return evaluationsFor(AssessmentFormsStore.demoStudentYearLevel)
        .firstWhere((evaluation) => evaluation.id == id);
  }

  /// Preview of an unpublished draft, never listed to students.
  static DemoAssessmentDefinition fromDraft(AssessmentForm form) {
    return fromVersion(form.id, form.icon, form.latest);
  }
}
