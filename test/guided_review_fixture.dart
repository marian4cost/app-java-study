import 'package:flutter_test/flutter_test.dart';
import 'package:java_gamificado/lesson_content.dart';

Future<void> completeGuidance(WidgetTester tester, Exercise exercise) async {
  Future<void> tap(String text) async {
    final target = find.text(text);
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  final coaching = exercise.coaching!;
  final transfer = coaching['transfer'] as Json;
  await tap('Revisar meu erro');
  expect(find.text('Revisão guiada'), findsOneWidget);
  expect(find.text(coaching['title'] as String), findsOneWidget);
  await tap('Aplicar em outro exemplo');
  await tap((transfer['options'] as List)[transfer['answer'] as int] as String);
  await tap('Conferir resposta');
  expect(find.text('Resposta correta'), findsOneWidget);
  await tap('Continuar');
}
