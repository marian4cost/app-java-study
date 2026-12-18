import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:java_gamificado/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'course_fixture.dart';

void main() {
  testWidgets('Mundos levam ao marco vertical e Filas aponta a fase pendente', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({'onboarding.completed': true});
    final preferences = await SharedPreferences.getInstance();
    final pending = loadLesson('curriculum/1-3.json');
    final stacks = loadLesson('pilhas.json');
    final queue = loadLesson('curriculum/5-2.json');
    final course = CourseFixture([
      pending,
      loadLesson('curriculum/2-1.json'),
      loadLesson('curriculum/3-1.json'),
      loadLesson('curriculum/4-1.json'),
      stacks,
      queue,
    ]);
    await course.complete(stacks);
    await tester.pumpWidget(JavaApp(preferences: preferences, store: course));
    final marker1 = find.text('Mundo 1 · Mundo atual');
    final marker5 = find.text('Mundo 5');
    expect(
      tester.getTopLeft(marker1).dy,
      lessThan(tester.getTopLeft(marker5).dy),
    );

    await tester.tap(find.byTooltip('Ver Mundos'));
    await tester.pumpAndSettle();
    final world = find.text('Mundo 5 · Estruturas de Dados 1');
    await tester.scrollUntilVisible(
      world,
      150,
      scrollable: find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(world);
    await tester.pumpAndSettle();
    await tester.tap(world);
    await tester.pumpAndSettle();
    expect(marker5.hitTestable(), findsOneWidget);
    expect(find.bySemanticsLabel('Pilhas e o topo, concluída'), findsOneWidget);

    final queueNode = find.byKey(ValueKey('trail.phase.${queue.id}'));
    await tester.ensureVisible(queueNode);
    await tester.pumpAndSettle();
    await tester.tap(queueNode);
    await tester.pumpAndSettle();
    expect(find.text('Antes, conclua ${pending.title}.'), findsOneWidget);
    await tester.tap(find.text('Ir à fase pendente'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(ValueKey('trail.phase.${pending.id}')).hitTestable(),
      findsOneWidget,
    );
    expect(course.xp, stacks.xp);
  });
}
