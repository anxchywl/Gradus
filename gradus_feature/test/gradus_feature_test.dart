import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradus_feature/gradus_feature.dart';
import 'package:gradus_feature/src/application/gradus_controller.dart';

import 'support/host_theme.dart';

class _CountingController extends GradusController {
  _CountingController({required super.transcript, required super.scales});

  int disposals = 0;

  @override
  void dispose() {
    disposals++;
    super.dispose();
  }
}

class _CountingDependencies extends GradusDependencies {
  _CountingDependencies()
    : super(
        transcript: createSampleDependencies().transcript,
        scales: const StaticGradeScaleRepository(),
      );

  final List<_CountingController> created = [];

  @override
  GradusController createController() {
    final controller = _CountingController(
      transcript: transcript,
      scales: scales,
    );
    created.add(controller);
    return controller;
  }
}

Widget _host(
  GradusDependencies dependencies, {
  required String accountId,
  required String token,
}) => MaterialApp(
  theme: hostTheme(),
  home: GradusFeature(
    session: GradusSession(
      idToken: ({forceRefresh = false}) async => token,
      accountId: accountId,
      onSessionExpired: () async => false,
    ),
    dependencies: dependencies,
    config: const GradusConfig.sample(),
  ),
);

void main() {
  testWidgets('a rotated token keeps the controller and what it loaded', (
    tester,
  ) async {
    final dependencies = _CountingDependencies();
    await tester.pumpWidget(
      _host(dependencies, accountId: 'student-1', token: 'first'),
    );
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      _host(dependencies, accountId: 'student-1', token: 'second'),
    );
    await tester.pumpAndSettle();

    expect(dependencies.created, hasLength(1));
    expect(dependencies.created.single.disposals, 0);
  });

  testWidgets('a new account retires the controller', (tester) async {
    final dependencies = _CountingDependencies();
    await tester.pumpWidget(
      _host(dependencies, accountId: 'student-1', token: 'a-token'),
    );
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      _host(dependencies, accountId: 'student-2', token: 'a-token'),
    );
    await tester.pumpAndSettle();

    expect(dependencies.created, hasLength(2));
    expect(dependencies.created.first.disposals, 1);
    expect(dependencies.created.last.disposals, 0);
  });
}
