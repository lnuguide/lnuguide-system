import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lnu_guide/core/live/form_response_api.dart';

void main() {
  final endpoint = Uri.parse('https://example.test/api/form-response');

  test('sends only actual answers with the signed-in token', () async {
    final api = FormResponseApi(
      endpoint: endpoint,
      tokenProvider: () async => 'token',
      client: MockClient((request) async {
        expect(request.url, endpoint);
        expect(request.headers['Authorization'], 'Bearer token');
        expect(jsonDecode(request.body), {
          'formId': 'form1',
          'versionNumber': 2,
          'answers': {
            'choice': ['a', 'b'],
            'text': 'My own answer',
            'rating': 4,
          },
          'submit': false,
        });
        return http.Response(
          jsonEncode({
            'status': 'draft',
            'answeredCount': 3,
            'questionCount': 4,
            'score': null,
            'maxScore': null,
          }),
          200,
        );
      }),
    );
    final result = await api.save(
      formId: 'form1',
      versionNumber: 2,
      answers: {
        'choice': ChoiceResponseAnswer(['a', 'b']),
        'text': const TextResponseAnswer('My own answer'),
        'rating': const ScaleResponseAnswer(4),
      },
      submit: false,
    );
    expect(result.submitted, isFalse);
    expect(result.answeredCount, 3);
    expect(result.score, isNull);
  });

  test('returns actual server score after submission', () async {
    final api = FormResponseApi(
      endpoint: endpoint,
      tokenProvider: () async => 'token',
      client: MockClient(
        (_) async => http.Response(
          '{"status":"submitted","answeredCount":1,"questionCount":1,"score":2,"maxScore":5}',
          200,
        ),
      ),
    );
    final result = await api.save(
      formId: 'form1',
      versionNumber: 1,
      answers: {
        'q': ChoiceResponseAnswer(['a']),
      },
      submit: true,
    );
    expect(result.submitted, isTrue);
    expect(result.score, 2);
    expect(result.maxScore, 5);
  });

  test('rejects missing session and reports server failure', () async {
    final missing = FormResponseApi(
      endpoint: endpoint,
      tokenProvider: () async => null,
      client: MockClient((_) async => throw StateError('Must not call server')),
    );
    await expectLater(
      missing.save(formId: 'f', versionNumber: 1, answers: {}, submit: false),
      throwsA(
        isA<FormResponseException>().having(
          (e) => e.message,
          'message',
          'Please sign in again.',
        ),
      ),
    );
    final rejected = FormResponseApi(
      endpoint: endpoint,
      tokenProvider: () async => 'token',
      client: MockClient(
        (_) async => http.Response('{"message":"This form is not open."}', 400),
      ),
    );
    await expectLater(
      rejected.save(formId: 'f', versionNumber: 1, answers: {}, submit: true),
      throwsA(
        isA<FormResponseException>().having(
          (e) => e.message,
          'message',
          'This form is not open.',
        ),
      ),
    );
  });

  test(
    'never treats malformed or mismatched server replies as success',
    () async {
      for (final body in [
        'not json',
        '{}',
        '{"status":"draft","answeredCount":1,"questionCount":1,"score":null,"maxScore":null}',
        '{"status":"submitted","answeredCount":2,"questionCount":1,"score":null,"maxScore":null}',
        '{"status":"submitted","answeredCount":1,"questionCount":1,"score":2,"maxScore":null}',
        '{"status":"submitted","answeredCount":1,"questionCount":1}',
        '{"status":"submitted","answeredCount":1,"questionCount":1,"score":6,"maxScore":5}',
      ]) {
        final api = FormResponseApi(
          endpoint: endpoint,
          tokenProvider: () async => 'token',
          client: MockClient((_) async => http.Response(body, 200)),
        );
        await expectLater(
          api.save(formId: 'f', versionNumber: 1, answers: {}, submit: true),
          throwsA(isA<FormResponseException>()),
        );
      }
    },
  );
}
