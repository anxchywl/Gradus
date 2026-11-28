import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradus_feature/gradus_feature.dart';
import 'package:gradus_feature/src/presentation/assignment_form.dart';
import 'package:gradus_feature/src/presentation/course_form.dart';
import 'package:gradus_feature/src/presentation/semester_form.dart';
import 'package:numer_ui/compat.dart';

import '../support/host_theme.dart';

class _FakeTranscriptRepository implements TranscriptRepository {
  Transcript transcript = Transcript(
    semesters: [Semester(id: 'fall', name: 'Fall 2026', position: 1)],
    courses: [
      Course(
        id: 'c1',
        semesterId: 'fall',
        title: 'Linear Algebra',
        credits: 8,
        grade: const Grade(letter: 'A', qualityPoints: 4),
      ),
    ],
  );

  @override
  Future<Transcript> load() async => transcript;

  @override
  Future<void> save(Transcript next) async => transcript = next;
}

Widget _feature() => GradusFeature(
  session: GradusSession(
    idToken: ({forceRefresh = false}) async => 'a-token',
    accountId: 'student-1',
    onSessionExpired: () async => false,
  ),
  dependencies: GradusDependencies(
    transcript: _FakeTranscriptRepository(),
    scales: const StaticGradeScaleRepository(),
  ),
  config: const GradusConfig.sample(),
  chrome: GradusChrome.host,
);

// a superapp tab with its own navigator, so a sheet opens above the feature
Future<void> _pumpTab(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: hostTheme(),
      home: Navigator(
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          builder: (_) => Material(child: _feature()),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _open(WidgetTester tester, Finder control) async {
  await tester.tap(control);
  await tester.pumpAndSettle();
}

// nothing in a widget test raises the view's insets on its own
Future<void> _typeInto(WidgetTester tester, Finder field) async {
  tester.view.viewInsets = const FakeViewPadding(bottom: 300);
  addTearDown(tester.view.resetViewInsets);
  await tester.tap(field);
  await tester.pumpAndSettle();
}

Finder _in<T extends Widget>(String text) =>
    find.descendant(of: find.byType(T), matching: find.text(text));

void main() {
  testWidgets('the course form folds to the field and Done brings it back', (
    tester,
  ) async {
    await _pumpTab(tester);
    await _open(tester, find.widgetWithText(AppCard, 'Add course'));

    await _typeInto(tester, find.byType(TextFormField).first);

    expect(_in<CourseForm>('Add course'), findsNothing);
    expect(_in<CourseForm>('Done'), findsOneWidget);

    await _open(tester, _in<CourseForm>('Done'));

    expect(_in<CourseForm>('Add course'), findsOneWidget);
    expect(_in<CourseForm>('Done'), findsNothing);
  });

  testWidgets(
    'the assignment form folds to the field and Done brings it back',
    (tester) async {
      await _pumpTab(tester);
      await _open(tester, find.text('Linear Algebra'));
      await _open(tester, find.widgetWithText(AppCard, 'Add assignment'));

      await _typeInto(tester, find.byType(TextFormField).first);

      expect(_in<AssignmentForm>('Add assignment'), findsNothing);
      expect(_in<AssignmentForm>('Done'), findsOneWidget);

      await _open(tester, _in<AssignmentForm>('Done'));

      expect(_in<AssignmentForm>('Add assignment'), findsOneWidget);
      expect(_in<AssignmentForm>('Done'), findsNothing);
    },
  );

  testWidgets('the one-field semester form keeps its own button while typing', (
    tester,
  ) async {
    await _pumpTab(tester);
    await _open(tester, find.widgetWithText(AppCard, 'Semester GPA'));

    await _typeInto(tester, find.byType(TextFormField));

    expect(_in<SemesterForm>('Edit semester'), findsNothing);
    expect(_in<SemesterForm>('Delete'), findsNothing);
    expect(_in<SemesterForm>('Save'), findsOneWidget);
    expect(_in<SemesterForm>('Done'), findsNothing);

    tester.view.resetViewInsets();
    await tester.pumpAndSettle();

    expect(_in<SemesterForm>('Edit semester'), findsOneWidget);
    expect(_in<SemesterForm>('Delete'), findsOneWidget);
  });

  testWidgets('the selected semester is painted apart from the others', (
    tester,
  ) async {
    await _pumpTab(tester);

    Color? fillOf(String label) {
      final ink = tester.widget<Ink>(
        find.ancestor(of: find.text(label), matching: find.byType(Ink)),
      );
      return (ink.decoration as BoxDecoration?)?.color;
    }

    expect(fillOf('Fall 2026'), hostTheme().colorScheme.primary);
    expect(fillOf('All semesters'), isNull);
  });
}
