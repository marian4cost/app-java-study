import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:java_gamificado/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'course_fixture.dart';

void main() {
  testWidgets(
    'Trilha segue os Mundos verticalmente e Filas respeita o piloto concluído',
    (tester) async {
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
      final marker1 = find.text('Mundo 1');
      final marker5 = find.text('Mundo 5');
      expect(
        tester.getTopLeft(marker1).dy,
        lessThan(tester.getTopLeft(marker5).dy),
      );

      expect(find.byTooltip('Ver Mundos'), findsNothing);
      expect(find.bySemanticsLabel('Cafés: 5/5'), findsOneWidget);
      await tester.ensureVisible(marker5);
      await tester.pumpAndSettle();
      expect(marker5.hitTestable(), findsOneWidget);
      expect(
        find.bySemanticsLabel('Pilhas e o topo, concluída'),
        findsOneWidget,
      );

      final queueNode = find.byKey(ValueKey('trail.phase.${queue.id}'));
      await tester.ensureVisible(queueNode);
      await tester.pumpAndSettle();
      await tester.tap(queueNode);
      await tester.pumpAndSettle();
      expect(find.text('Começar lição'), findsOneWidget);
      expect(course.isComplete(pending.id), isFalse);
      expect(course.xp, stacks.xp);
    },
  );
  testWidgets('tema segue o sistema e Perfil reúne os troféus sem exibir XP', (
    tester,
  ) async {
    final dispatcher = tester.platformDispatcher;
    dispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(dispatcher.clearPlatformBrightnessTestValue);
    SharedPreferences.setMockInitialValues({'onboarding.completed': true});
    final preferences = await SharedPreferences.getInstance();
    final intro = loadLesson('curriculum/1-1.json');
    final control = loadLesson('curriculum/2-1.json');
    final course = CourseFixture([
      intro,
      loadLesson('curriculum/1-2.json'),
      control,
    ]);
    await course.passPlacement('controle');
    await course.complete(control);
    await course.passProficiency('controle');
    await tester.pumpWidget(JavaApp(preferences: preferences, store: course));
    final appBar = find.byType(AppBar).first;
    expect(Theme.of(tester.element(appBar)).brightness, Brightness.light);
    expect(find.byIcon(Icons.local_cafe_rounded), findsOneWidget);

    dispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(appBar)).brightness, Brightness.dark);
    await tester.tap(find.text('Perfil').hitTestable());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Conquistas'));
    await tester.pumpAndSettle();

    expect(find.text('Prova final de proficiência'), findsOneWidget);
    expect(find.text('Prova de nivelamento'), findsOneWidget);
    expect(find.text('Mundo concluído'), findsOneWidget);
    expect(find.text(control.title).hitTestable(), findsOneWidget);
    expect(find.textContaining('XP').hitTestable(), findsNothing);
    expect(course.completedPhases, 1);
  });
}
