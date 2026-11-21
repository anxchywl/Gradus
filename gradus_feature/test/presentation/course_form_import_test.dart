import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradus_feature/gradus_feature.dart';
import 'package:gradus_feature/src/data/http_syllabus_importer.dart';
import 'package:gradus_feature/src/l10n/gradus_strings.dart';
import 'package:gradus_feature/src/presentation/course_form.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:numer_ui/compat.dart';

import '../support/host_theme.dart';

const SyllabusDraft complete = SyllabusDraft(
  code: 'MATH 273',
  title: 'Linear Algebra',
  credits: 8,
  creditUnit: 'ECTS',
  term: 'Fall 2026',
  assessments: [
    SyllabusAssessment(name: 'Midterm', weight: 40),
    SyllabusAssessment(name: 'Final', weight: 60),
  ],
);

Widget host({
  Future<SyllabusDraft?> Function()? onImport,
  void Function(Course)? onSaved,
  Locale? locale,
}) => MaterialApp(
  theme: hostTheme(),
  locale: locale,
  supportedLocales: supportedGradusLocales,
  localizationsDelegates: const [
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: Builder(
    builder: (context) => Scaffold(
      body: Center(
        child: AppPrimaryButton(
          text: 'open',
          onPressed: () async {
            final course = await showNumerFormSheet<Course>(
              context,
              builder: (_) => GradusStringsScope(
                child: CourseForm(
                  scale: const FourPointScale(),
                  semesters: [Semester(id: 's1', name: 'Fall 2026')],
                  initialSemesterId: 's1',
                  onImportSyllabus: onImport,
                ),
              ),
            );
            if (course != null) onSaved?.call(course);
          },
        ),
      ),
    ),
  ),
);

// the sheet grows with the proposal, and a control scrolled off the bottom of
// a 600pt test viewport cannot be tapped
Future<void> openSheet(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  // the three text fields of the course form, in the order they are built
  Iterable<bool> fieldStates(WidgetTester tester) => tester
      .widgetList<TextField>(find.byType(TextField))
      .map((field) => field.enabled ?? true);

  testWidgets('the fields are locked while a read is in flight', (
    tester,
  ) async {
    final pending = Completer<SyllabusDraft?>();
    await tester.pumpWidget(host(onImport: () => pending.future));
    await openSheet(tester);

    expect(fieldStates(tester), everyElement(isTrue));

    await tester.tap(find.text('Fill from syllabus'));
    await tester.pump();

    // a draft is about to overwrite these, so they must not be typed into
    expect(fieldStates(tester), everyElement(isFalse));

    pending.complete(complete);
    await tester.pumpAndSettle();

    expect(fieldStates(tester), everyElement(isTrue));
  });

  testWidgets('save is refused while a read is in flight', (tester) async {
    Course? saved;
    final pending = Completer<SyllabusDraft?>();
    await tester.pumpWidget(
      host(onImport: () => pending.future, onSaved: (course) => saved = course),
    );
    await openSheet(tester);

    await tester.enterText(find.byType(TextFormField).at(1), 'Typed by hand');
    await tester.tap(find.text('Fill from syllabus'));
    await tester.pump();

    await tester.tap(find.text('Save'), warnIfMissed: false);
    await tester.pump();

    // saving mid-read would store a form the draft is about to change
    expect(saved, isNull);

    pending.complete(complete);
    await tester.pumpAndSettle();
  });

  testWidgets('a read that fails gives the fields back', (tester) async {
    await tester.pumpWidget(
      host(
        onImport: () async =>
            throw const SyllabusImportFailure(SyllabusImportProblem.network),
      ),
    );
    await openSheet(tester);

    await tester.tap(find.text('Fill from syllabus'));
    await tester.pumpAndSettle();

    expect(fieldStates(tester), everyElement(isTrue));
  });

  testWidgets('a read that runs long says so rather than looking stuck', (
    tester,
  ) async {
    final pending = Completer<SyllabusDraft?>();
    await tester.pumpWidget(host(onImport: () => pending.future));
    await openSheet(tester);

    await tester.tap(find.text('Fill from syllabus'));
    await tester.pump();

    expect(find.text('Reading the syllabus'), findsOneWidget);
    expect(find.text('Still reading, this can take a moment'), findsNothing);

    // a read that has gone on this long is indistinguishable from a hang
    await tester.pump(importPatience);

    expect(find.text('Reading the syllabus'), findsNothing);
    expect(find.text('Still reading, this can take a moment'), findsOneWidget);

    pending.complete(complete);
    await tester.pumpAndSettle();

    expect(find.text('Still reading, this can take a moment'), findsNothing);
    expect(find.text('Filled from syllabus'), findsOneWidget);
  });

  testWidgets('a read that returns quickly never escalates the wait', (
    tester,
  ) async {
    await tester.pumpWidget(host(onImport: () async => complete));
    await openSheet(tester);

    await tester.tap(find.text('Fill from syllabus'));
    await tester.pumpAndSettle();

    expect(find.text('Still reading, this can take a moment'), findsNothing);
  });

  testWidgets('the wait cannot be started twice, which would be paid twice', (
    tester,
  ) async {
    var calls = 0;
    final pending = Completer<SyllabusDraft?>();
    await tester.pumpWidget(
      host(
        onImport: () {
          calls++;
          return pending.future;
        },
      ),
    );
    await openSheet(tester);

    await tester.tap(find.text('Fill from syllabus'));
    await tester.pump();
    await tester.tap(find.text('Reading the syllabus'), warnIfMissed: false);
    await tester.pump();

    expect(calls, 1);

    pending.complete(null);
    await tester.pumpAndSettle();
  });

  testWidgets('leaving mid-read does not leave a timer behind', (tester) async {
    final pending = Completer<SyllabusDraft?>();
    await tester.pumpWidget(host(onImport: () => pending.future));
    await openSheet(tester);

    await tester.tap(find.text('Fill from syllabus'));
    await tester.pump();

    // the sheet closing while a read is in flight must not strand the timer;
    // it has no cancel of its own, so it is left the way a sheet is dismissed
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    pending.complete(complete);
    await tester.pumpAndSettle();
  });

  testWidgets('the control is absent when no syllabus can be read', (
    tester,
  ) async {
    await tester.pumpWidget(host());
    await openSheet(tester);

    expect(find.text('Fill from syllabus'), findsNothing);
  });

  testWidgets('an import fills the fields and says only that it did', (
    tester,
  ) async {
    await tester.pumpWidget(host(onImport: () async => complete));
    await openSheet(tester);

    await tester.tap(find.text('Fill from syllabus'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextFormField, 'MATH 273'), findsOneWidget);
    expect(
      find.widgetWithText(TextFormField, 'Linear Algebra'),
      findsOneWidget,
    );
    expect(find.widgetWithText(TextFormField, '8'), findsOneWidget);
    // the assignments are reviewed on the course once saved, not listed here
    expect(find.text('Filled from syllabus'), findsOneWidget);
    expect(find.text('Midterm'), findsNothing);
    expect(find.textContaining('assignments'), findsNothing);
  });

  testWidgets('a finished read is not started again from the card', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      host(
        onImport: () async {
          calls++;
          return complete;
        },
      ),
    );
    await openSheet(tester);
    await tester.tap(find.text('Fill from syllabus'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Filled from syllabus'));
    await tester.pumpAndSettle();

    expect(calls, 1);
  });

  testWidgets('nothing is saved until save is tapped', (tester) async {
    Course? saved;
    await tester.pumpWidget(
      host(onImport: () async => complete, onSaved: (course) => saved = course),
    );
    await openSheet(tester);

    await tester.tap(find.text('Fill from syllabus'));
    await tester.pumpAndSettle();

    expect(saved, isNull);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.assignments.length, 2);
    expect(saved!.assignments.first.name, 'Midterm');
    // a syllabus states weights, never a maximum score
    expect(saved!.assignments.first.maximumScore, 100);
    // the grade stays unset, and every score stays unmarked
    expect(saved!.grade, isNull);
    expect(saved!.assignments.every((entry) => !entry.isGraded), isTrue);
  });

  testWidgets('a partial draft names what it could not find', (tester) async {
    await tester.pumpWidget(
      host(onImport: () async => const SyllabusDraft(title: 'Linear Algebra')),
    );
    await openSheet(tester);

    await tester.tap(find.text('Fill from syllabus'));
    await tester.pumpAndSettle();

    expect(
      find.text('Not found in the syllabus: code, credits, assignments'),
      findsOneWidget,
    );
  });

  testWidgets('weights over budget are left out rather than scaled', (
    tester,
  ) async {
    Course? saved;
    await tester.pumpWidget(
      host(
        onImport: () async => const SyllabusDraft(
          code: 'MATH 273',
          title: 'Linear Algebra',
          credits: 8,
          assessments: [
            SyllabusAssessment(name: 'Midterm', weight: 70),
            SyllabusAssessment(name: 'Final', weight: 70),
          ],
        ),
        onSaved: (course) => saved = course,
      ),
    );
    await openSheet(tester);
    await tester.tap(find.text('Fill from syllabus'));
    await tester.pumpAndSettle();

    expect(find.textContaining('more than a course can hold'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    // the course keeps what was read about it; trimming the weights to fit
    // would be a guess, so none of them are kept
    expect(saved!.title, 'Linear Algebra');
    expect(saved!.assignments, isEmpty);
  });

  testWidgets('a refusal is named rather than passing silently', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        onImport: () async =>
            throw const SyllabusImportFailure(SyllabusImportProblem.noText),
      ),
    );
    await openSheet(tester);

    await tester.tap(find.text('Fill from syllabus'));
    await tester.pumpAndSettle();

    expect(find.textContaining('no text to read'), findsOneWidget);
  });

  const dailyLimitMessages = {
    'en': 'Daily syllabus import limit reached. Try again tomorrow.',
    'ru': 'Достигнут дневной лимит импорта силлабусов. Попробуйте завтра.',
    'kk':
        'Силлабусты импорттаудың күндік лимиті таусылды. Ертең қайталап көріңіз.',
  };
  for (final code in ['daily_limit', 'daily_budget_exhausted']) {
    for (final entry in dailyLimitMessages.entries) {
      testWidgets('$code asks the student to try tomorrow in ${entry.key}', (
        tester,
      ) async {
        final importer = HttpSyllabusImporter(
          baseUri: Uri.parse('https://gradus.example.test/'),
          idToken: ({forceRefresh = false}) async => 'a-token',
          onSessionExpired: () async => false,
          client: MockClient(
            (_) async => http.Response('{"error":{"code":"$code"}}', 429),
          ),
          pickFile: () async => '%PDF-1.4 a syllabus'.codeUnits,
        );
        await tester.pumpWidget(
          host(locale: Locale(entry.key), onImport: importer.importFromFile),
        );
        await openSheet(tester);
        final strings = GradusStrings.of(
          tester.element(find.byType(CourseForm)),
        );
        await tester.tap(find.text(strings.importFromSyllabus));
        await tester.pumpAndSettle();

        expect(find.text(entry.value), findsOneWidget);
        expect(find.text(strings.importRateLimited), findsNothing);
      });
    }
  }

  const campusMessages = {
    'en': 'To import a syllabus, sign in with a verified @nu.edu.kz account.',
    'ru':
        'Чтобы импортировать силлабус, войдите с подтверждённой почтой @nu.edu.kz.',
    'kk': 'Силлабусты импорттау үшін расталған @nu.edu.kz поштасымен кіріңіз.',
  };
  for (final entry in campusMessages.entries) {
    testWidgets(
      'a campus refusal is shown in ${entry.key} without refreshing',
      (tester) async {
        var requests = 0;
        var refreshes = 0;
        final importer = HttpSyllabusImporter(
          baseUri: Uri.parse('https://gradus.example.test/'),
          idToken: ({forceRefresh = false}) async => 'a-token',
          onSessionExpired: () async {
            refreshes++;
            return true;
          },
          client: MockClient((_) async {
            requests++;
            return http.Response(
              '{"error":{"code":"campus_account_required"}}',
              403,
            );
          }),
          pickFile: () async => '%PDF-1.4 a syllabus'.codeUnits,
        );
        await tester.pumpWidget(
          host(locale: Locale(entry.key), onImport: importer.importFromFile),
        );
        await openSheet(tester);
        final strings = GradusStrings.of(
          tester.element(find.byType(CourseForm)),
        );
        await tester.tap(find.text(strings.importFromSyllabus));
        await tester.pumpAndSettle();

        expect(requests, 1);
        expect(refreshes, 0);
        expect(find.text(entry.value), findsOneWidget);
      },
    );
  }

  testWidgets('a cancelled picker changes nothing', (tester) async {
    await tester.pumpWidget(host(onImport: () async => null));
    await openSheet(tester);

    await tester.tap(find.text('Fill from syllabus'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Not found'), findsNothing);
    expect(find.textContaining('could not'), findsNothing);
  });

  testWidgets('the divider offers typing until a read has filled the form', (
    tester,
  ) async {
    await tester.pumpWidget(host(onImport: () async => complete));
    await openSheet(tester);

    expect(find.text('OR ENTER IT YOURSELF'), findsOneWidget);

    await tester.tap(find.text('Fill from syllabus'));
    await tester.pumpAndSettle();

    expect(find.text('OR ENTER IT YOURSELF'), findsNothing);
  });
}
