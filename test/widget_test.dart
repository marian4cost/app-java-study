import 'package:flutter_test/flutter_test.dart';
import 'package:java_gamificado/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('calibra quatro passos e salva as duas respostas do último', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    await tester.pumpWidget(JavaApp(preferences: preferences));

    for (final choice in [
      'Aprender do zero',
      '10 minutos/dia',
      'Exemplo prático',
    ]) {
      await tester.tap(find.text(choice));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
    }

    await tester.tap(find.text('Sozinho'));
    await tester.scrollUntilVisible(find.text('Começando agora'), 150);
    await tester.tap(find.text('Começando agora'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Começar'));
    await tester.pumpAndSettle();

    expect(find.text('Estruturas de Dados 1'), findsOneWidget);
    await tester.tap(find.text('Pilhas'));
    await tester.pumpAndSettle();
    expect(find.text('Começar +25 XP'), findsOneWidget);
    expect(preferences.getInt('onboarding.social'), 0);
    expect(preferences.getInt('onboarding.level'), 0);
    expect(preferences.getBool('onboarding.completed'), true);
  });
}
