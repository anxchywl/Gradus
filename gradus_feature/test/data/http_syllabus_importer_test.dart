import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradus_feature/gradus_feature.dart' show GradusIdToken;
import 'package:gradus_feature/src/data/http_syllabus_importer.dart';
import 'package:gradus_feature/src/domain/errors.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final Uri base = Uri.parse('https://gradus.example.test/');
final List<int> pdfBytes = utf8.encode('%PDF-1.4 a syllabus');

String body(Map<String, Object?> data) => jsonEncode({
  'data': data,
  'meta': {'request_id': 'r-1'},
});

String errorBody(String code) => jsonEncode({
  'error': {'code': code, 'message': 'no', 'request_id': 'r-1'},
});

HttpSyllabusImporter importerFor(
  MockClient client, {
  List<int>? picked = const [],
  GradusIdToken? idToken,
  Future<bool> Function()? onSessionExpired,
}) => HttpSyllabusImporter(
  baseUri: base,
  idToken: idToken ?? ({forceRefresh = false}) async => 'a-token',
  onSessionExpired: onSessionExpired ?? () async => false,
  client: client,
  pickFile: () async => picked != null && picked.isEmpty ? pdfBytes : picked,
);

// a host whose token rotates, answering a refusal the way the test says
class _FakeSession {
  _FakeSession({this.renews = true});

  final bool renews;
  int tokensAsked = 0;
  int expirations = 0;

  Future<String> idToken({bool forceRefresh = false}) async =>
      'token-${++tokensAsked}';

  Future<bool> onSessionExpired() async {
    expirations++;
    return renews;
  }
}

class _FakePicker extends FilePicker {
  _FakePicker(this.file);

  final PlatformFile file;
  bool? askedForData;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = true,
    int compressionQuality = 30,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    askedForData = withData;
    return FilePickerResult([file]);
  }
}

HttpSyllabusImporter pickingImporter(MockClient client) => HttpSyllabusImporter(
  baseUri: base,
  idToken: ({forceRefresh = false}) async => 'a-token',
  onSessionExpired: () async => false,
  client: client,
);

final Matcher refusedAsUnavailable = throwsA(
  isA<SyllabusImportFailure>().having(
    (failure) => failure.problem,
    'problem',
    SyllabusImportProblem.unavailable,
  ),
);

void main() {
  test('a draft is read out of the response', () async {
    final importer = importerFor(
      MockClient(
        (request) async => http.Response(
          body({
            'code': 'MATH 273',
            'title': 'Linear Algebra',
            'credits': 8,
            'creditUnit': 'ECTS',
            'term': 'Fall 2026',
            'assessments': [
              {'name': 'Midterm', 'weight': 40},
            ],
          }),
          200,
        ),
      ),
    );

    final draft = await importer.importFromFile();

    expect(draft!.code, 'MATH 273');
    expect(draft.creditUnit, 'ECTS');
    expect(draft.assessments.single.name, 'Midterm');
  });

  test('the token and the document travel as the server expects', () async {
    late http.Request seen;
    final importer = importerFor(
      MockClient((request) async {
        seen = request;
        return http.Response(body({'code': 'MATH 273'}), 200);
      }),
    );

    await importer.importFromFile();

    expect(seen.headers['Authorization'], 'Bearer a-token');
    expect(seen.headers['Content-Type'], 'application/pdf');
    expect(seen.headers['Idempotency-Key']!.length, greaterThanOrEqualTo(16));
    expect(seen.url.path, '/api/v1/syllabus-extractions');
    expect(seen.bodyBytes, pdfBytes);
  });

  test('a cancelled picker is not a failure', () async {
    var called = false;
    final importer = importerFor(
      MockClient((request) async {
        called = true;
        return http.Response(body({}), 200);
      }),
      picked: null,
    );

    expect(await importer.importFromFile(), isNull);
    expect(called, isFalse);
  });

  test('a file that is not a pdf never reaches the network', () async {
    var called = false;
    final importer = importerFor(
      MockClient((request) async {
        called = true;
        return http.Response(body({}), 200);
      }),
      picked: utf8.encode('MZ an executable'),
    );

    await expectLater(
      importer.importFromFile(),
      throwsA(
        isA<SyllabusImportFailure>().having(
          (failure) => failure.problem,
          'problem',
          SyllabusImportProblem.unsupportedType,
        ),
      ),
    );
    expect(called, isFalse);
  });

  test('a word document is sent, and declares itself as one', () async {
    String? sentType;
    final importer = importerFor(
      MockClient((request) async {
        sentType = request.headers['content-type'];
        return http.Response(body({'code': 'MATH 162'}), 200);
      }),
      picked: [0x50, 0x4b, 0x03, 0x04, ...utf8.encode('a docx')],
    );

    await importer.importFromFile();

    expect(sentType, contains('wordprocessingml.document'));
  });

  test('a pdf still declares itself as a pdf', () async {
    String? sentType;
    final importer = importerFor(
      MockClient((request) async {
        sentType = request.headers['content-type'];
        return http.Response(body({'code': 'MATH 162'}), 200);
      }),
      picked: utf8.encode('%PDF-1.4 a syllabus'),
    );

    await importer.importFromFile();

    expect(sentType, 'application/pdf');
  });

  test('an oversized file never reaches the network', () async {
    var called = false;
    final importer = importerFor(
      MockClient((request) async {
        called = true;
        return http.Response(body({}), 200);
      }),
      picked: List<int>.filled(maximumSyllabusBytes + 1, 0x25),
    );

    await expectLater(
      importer.importFromFile(),
      throwsA(isA<SyllabusImportFailure>()),
    );
    expect(called, isFalse);
  });

  test('the size of a picked file is checked before it is read', () async {
    // nothing is at this path, so reading it would fail in another way
    final picker = _FakePicker(
      PlatformFile(
        name: 'large.pdf',
        size: maximumSyllabusBytes + 1,
        path: '/nowhere/large.pdf',
      ),
    );
    FilePicker.platform = picker;

    await expectLater(
      pickingImporter(
        MockClient((request) async => http.Response(body({}), 200)),
      ).importFromFile(),
      throwsA(
        isA<SyllabusImportFailure>().having(
          (failure) => failure.problem,
          'problem',
          SyllabusImportProblem.tooLarge,
        ),
      ),
    );
    expect(picker.askedForData, isFalse);
  });

  test('a picked file is read from its path', () async {
    final folder = Directory.systemTemp.createTempSync('syllabus');
    addTearDown(() => folder.deleteSync(recursive: true));
    final file = File('${folder.path}/course.pdf')..writeAsBytesSync(pdfBytes);
    FilePicker.platform = _FakePicker(
      PlatformFile(name: 'course.pdf', size: pdfBytes.length, path: file.path),
    );
    late List<int> sent;

    await pickingImporter(
      MockClient((request) async {
        sent = request.bodyBytes;
        return http.Response(body({'code': 'MATH 273'}), 200);
      }),
    ).importFromFile();

    expect(sent, pdfBytes);
  });

  testWidgets('a server that never answers is given up', (tester) async {
    final importer = importerFor(
      MockClient((request) => Completer<http.Response>().future),
    );
    Object? failure;
    unawaited(
      importer.importFromFile().then<void>(
        (_) {},
        onError: (Object error) => failure = error,
      ),
    );

    await tester.pump(const Duration(seconds: 61));

    expect(
      failure,
      isA<SyllabusImportFailure>().having(
        (failure) => failure.problem,
        'problem',
        SyllabusImportProblem.unavailable,
      ),
    );
  });

  testWidgets('one limit holds for a renewed session too', (tester) async {
    var requests = 0;
    final importer = importerFor(
      MockClient((_) async {
        requests++;
        await Future<void>.delayed(const Duration(seconds: 40));
        return http.Response(errorBody('unauthorized'), 401);
      }),
      onSessionExpired: () async => true,
    );
    Object? failure;
    unawaited(
      importer.importFromFile().then<void>(
        (_) {},
        onError: (Object error) => failure = error,
      ),
    );
    await tester.pump(const Duration(seconds: 41));
    await tester.pump(const Duration(seconds: 20));

    expect(
      failure,
      isA<SyllabusImportFailure>().having(
        (it) => it.problem,
        'problem',
        SyllabusImportProblem.unavailable,
      ),
    );
    await tester.pump(const Duration(seconds: 60));
    expect(requests, 2);
  });

  testWidgets('a session renewed too late sends nothing more', (tester) async {
    var requests = 0;
    final renewed = Completer<bool>();
    final importer = importerFor(
      MockClient((_) async {
        requests++;
        return http.Response(errorBody('unauthorized'), 401);
      }),
      onSessionExpired: () => renewed.future,
    );
    Object? failure;
    unawaited(
      importer.importFromFile().then<void>(
        (_) {},
        onError: (Object error) => failure = error,
      ),
    );
    await tester.pump(const Duration(seconds: 61));
    expect(failure, isA<SyllabusImportFailure>());

    renewed.complete(true);
    await tester.pump();
    expect(requests, 1);
  });

  test('a response with nothing usable in it is a failure', () async {
    final importer = importerFor(
      MockClient((request) async => http.Response(body({}), 200)),
    );

    await expectLater(
      importer.importFromFile(),
      throwsA(
        isA<SyllabusImportFailure>().having(
          (failure) => failure.problem,
          'problem',
          SyllabusImportProblem.nothingFound,
        ),
      ),
    );
  });

  test('an entry missing a name or a weight is dropped', () async {
    final importer = importerFor(
      MockClient(
        (request) async => http.Response(
          body({
            'code': 'MATH 273',
            'assessments': [
              {'name': 'Speech Due'},
              {'weight': 20},
              {'name': '   ', 'weight': 10},
              {'name': 'Final', 'weight': 60},
            ],
          }),
          200,
        ),
      ),
    );

    final draft = await importer.importFromFile();

    expect(draft!.assessments.map((entry) => entry.name), ['Final']);
  });

  test('a weight the domain would refuse is dropped', () async {
    final importer = importerFor(
      MockClient(
        (request) async => http.Response(
          body({
            'code': 'MATH 273',
            'credits': 9999,
            'assessments': [
              {'name': 'Midterm', 'weight': 4000},
              {'name': 'Final', 'weight': 60},
            ],
          }),
          200,
        ),
      ),
    );

    final draft = await importer.importFromFile();

    expect(draft!.credits, isNull);
    expect(draft.assessments.map((entry) => entry.name), ['Final']);
  });

  test('each refusal keeps its own meaning', () async {
    final cases = <String, SyllabusImportProblem>{
      'document_unsupported_type': SyllabusImportProblem.unsupportedType,
      'document_encrypted': SyllabusImportProblem.encrypted,
      'document_has_no_text': SyllabusImportProblem.noText,
      'document_unreadable': SyllabusImportProblem.noText,
      'extraction_unavailable': SyllabusImportProblem.unavailable,
    };
    for (final entry in cases.entries) {
      final importer = importerFor(
        MockClient((request) async => http.Response(errorBody(entry.key), 422)),
      );

      await expectLater(
        importer.importFromFile(),
        throwsA(
          isA<SyllabusImportFailure>().having(
            (failure) => failure.problem,
            entry.key,
            entry.value,
          ),
        ),
      );
    }
  });

  test('a refused rate limit is reported as one', () async {
    final importer = importerFor(
      MockClient(
        (request) async => http.Response(errorBody('rate_limited'), 429),
      ),
    );

    await expectLater(
      importer.importFromFile(),
      throwsA(
        isA<SyllabusImportFailure>().having(
          (failure) => failure.problem,
          'problem',
          SyllabusImportProblem.rateLimited,
        ),
      ),
    );
  });

  test('an unreachable server is reported as a connection problem', () async {
    final importer = importerFor(
      MockClient((request) async => throw http.ClientException('no route')),
    );

    await expectLater(
      importer.importFromFile(),
      throwsA(
        isA<SyllabusImportFailure>().having(
          (failure) => failure.problem,
          'problem',
          SyllabusImportProblem.network,
        ),
      ),
    );
  });

  group('session', () {
    // each reply is served in turn, and every request is kept
    MockClient replying(List<int> statuses, List<http.Request> seen) =>
        MockClient((request) async {
          seen.add(request);
          final status = statuses[seen.length - 1];
          return status == 200
              ? http.Response(body({'code': 'MATH 273'}), 200)
              : http.Response(errorBody('unauthorized'), status);
        });

    test('a token is asked for once per request and sent as bearer', () async {
      final session = _FakeSession();
      final seen = <http.Request>[];
      final importer = importerFor(
        replying([200, 200], seen),
        idToken: session.idToken,
      );

      await importer.importFromFile();
      await importer.importFromFile();

      expect(session.tokensAsked, 2);
      expect(seen.map((request) => request.headers['Authorization']), [
        'Bearer token-1',
        'Bearer token-2',
      ]);
    });

    test('a renewed session repeats the same request once', () async {
      final session = _FakeSession();
      final seen = <http.Request>[];
      final importer = importerFor(
        replying([401, 200], seen),
        idToken: session.idToken,
        onSessionExpired: session.onSessionExpired,
      );

      final draft = await importer.importFromFile();

      expect(draft!.code, 'MATH 273');
      expect(session.expirations, 1);
      expect(seen.map((request) => request.headers['Authorization']), [
        'Bearer token-1',
        'Bearer token-2',
      ]);
      expect(
        seen.last.headers['Idempotency-Key'],
        seen.first.headers['Idempotency-Key'],
      );
    });

    test('a session that cannot be renewed sends nothing more', () async {
      final session = _FakeSession(renews: false);
      final seen = <http.Request>[];
      final importer = importerFor(
        replying([401], seen),
        idToken: session.idToken,
        onSessionExpired: session.onSessionExpired,
      );

      await expectLater(importer.importFromFile(), refusedAsUnavailable);
      expect(seen, hasLength(1));
      expect(session.expirations, 1);
    });

    test('a second refusal is not renewed again', () async {
      final session = _FakeSession();
      final seen = <http.Request>[];
      final importer = importerFor(
        replying([401, 401], seen),
        idToken: session.idToken,
        onSessionExpired: session.onSessionExpired,
      );

      await expectLater(importer.importFromFile(), refusedAsUnavailable);
      expect(seen, hasLength(2));
      expect(session.expirations, 1);
    });

    test('a token that cannot be had sends no request', () async {
      final seen = <http.Request>[];
      final importer = importerFor(
        replying([200], seen),
        idToken: ({forceRefresh = false}) async =>
            throw Exception('signed out'),
      );

      await expectLater(importer.importFromFile(), refusedAsUnavailable);
      expect(seen, isEmpty);
    });
  });
}
