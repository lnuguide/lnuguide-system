import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'live_backend.dart';

sealed class FormResponseAnswer {
  const FormResponseAnswer();

  Object toJson();
}

final class ChoiceResponseAnswer extends FormResponseAnswer {
  ChoiceResponseAnswer(Iterable<String> choiceIds)
    : choiceIds = List.unmodifiable(choiceIds);

  final List<String> choiceIds;

  @override
  Object toJson() => choiceIds;
}

final class TextResponseAnswer extends FormResponseAnswer {
  const TextResponseAnswer(this.text);

  final String text;

  @override
  Object toJson() => text;
}

final class ScaleResponseAnswer extends FormResponseAnswer {
  const ScaleResponseAnswer(this.value);

  final int value;

  @override
  Object toJson() => value;
}

class FormResponseResult {
  const FormResponseResult({
    required this.submitted,
    required this.answeredCount,
    required this.questionCount,
    required this.score,
    required this.maxScore,
  });

  final bool submitted;
  final int answeredCount;
  final int questionCount;
  final int? score;
  final int? maxScore;
}

class FormResponseException implements Exception {
  const FormResponseException(this.message);

  final String message;

  @override
  String toString() => message;
}

class FormResponseApi {
  static FormResponseApi instance = FormResponseApi();

  FormResponseApi({
    http.Client? client,
    Future<String?> Function()? tokenProvider,
    Uri? endpoint,
  }) : _client = client ?? http.Client(),
       _tokenProvider = tokenProvider ?? _firebaseToken,
       _endpoint = endpoint ?? LiveBackend.endpoint('form-response');

  final http.Client _client;
  final Future<String?> Function() _tokenProvider;
  final Uri _endpoint;

  static Future<String?> _firebaseToken() async {
    if (!LiveBackend.ready) return null;
    return FirebaseAuth.instance.currentUser?.getIdToken();
  }

  Future<FormResponseResult> save({
    required String formId,
    required int versionNumber,
    required Map<String, FormResponseAnswer> answers,
    required bool submit,
  }) async {
    String? token;
    try {
      token = await _tokenProvider();
    } on FirebaseAuthException {
      throw const FormResponseException(
        'Could not verify your session. Please sign in again.',
      );
    }
    if (token == null || token.isEmpty) {
      throw const FormResponseException('Please sign in again.');
    }

    http.Response response;
    try {
      response = await _client
          .post(
            _endpoint,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'formId': formId,
              'versionNumber': versionNumber,
              'answers': answers.map(
                (key, value) => MapEntry(key, value.toJson()),
              ),
              'submit': submit,
            }),
          )
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const FormResponseException(
        'The request timed out. Check your connection and try again.',
      );
    } on http.ClientException {
      throw const FormResponseException(
        'Could not reach LNUGuide. Check your connection and try again.',
      );
    }

    Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw const FormResponseException(
        'The server returned an invalid response. Please try again.',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw const FormResponseException(
        'The server returned an invalid response. Please try again.',
      );
    }
    if (response.statusCode != 200) {
      final message = decoded['message'];
      throw FormResponseException(
        message is String && message.isNotEmpty
            ? message
            : 'Could not save your response. Please try again.',
      );
    }
    final status = decoded['status'];
    final answered = decoded['answeredCount'];
    final total = decoded['questionCount'];
    final score = decoded['score'];
    final maxScore = decoded['maxScore'];
    if (!decoded.keys.toSet().containsAll({
          'status',
          'answeredCount',
          'questionCount',
          'score',
          'maxScore',
        }) ||
        status != (submit ? 'submitted' : 'draft') ||
        answered is! int ||
        total is! int ||
        answered < 0 ||
        total < 1 ||
        answered > total ||
        (score != null && score is! int) ||
        (maxScore != null && maxScore is! int) ||
        ((score == null) != (maxScore == null)) ||
        (score is int &&
            maxScore is int &&
            (score < 0 || maxScore < 1 || score > maxScore || !submit))) {
      throw const FormResponseException(
        'The server returned an invalid response. Please try again.',
      );
    }
    return FormResponseResult(
      submitted: submit,
      answeredCount: answered,
      questionCount: total,
      score: score as int?,
      maxScore: maxScore as int?,
    );
  }
}
