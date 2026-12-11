import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_workout/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> reopenWorkout(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(const MyApp());
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Restaura as marcações de um treino em andamento', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    final firstSet = find.byWidgetPredicate(
      (widget) =>
          widget is FilterChip && widget.tooltip == 'Agachamento, série 1',
    );
    final secondSet = find.byWidgetPredicate(
      (widget) =>
          widget is FilterChip && widget.tooltip == 'Agachamento, série 2',
    );

    await tester.tap(firstSet);
    await tester.tap(secondSet);
    await tester.pumpAndSettle();
    await reopenWorkout(tester);

    expect(find.text('Treino de hoje'), findsOneWidget);
    expect(find.text('2 de 9 séries'), findsOneWidget);
    expect(tester.widget<FilterChip>(firstSet).selected, isTrue);
    expect(tester.widget<FilterChip>(secondSet).selected, isTrue);

    await tester.tap(firstSet);
    await tester.pumpAndSettle();
    await reopenWorkout(tester);

    expect(find.text('1 de 9 séries'), findsOneWidget);
    expect(find.text('1 de 3 séries'), findsOneWidget);
    expect(tester.widget<FilterChip>(firstSet).selected, isFalse);
    expect(tester.widget<FilterChip>(secondSet).selected, isTrue);
  });

  testWidgets('Finaliza um treino parcial e restaura o resumo', (tester) async {
    tester.view.physicalSize = const Size(390, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    final finish = find.widgetWithText(FilledButton, 'Finalizar treino');
    final squat = find.ancestor(
      of: find.text('Agachamento'),
      matching: find.byType(Card),
    );
    final firstSet = find.descendant(of: squat, matching: find.text('Série 1'));
    final secondSet = find.descendant(
      of: squat,
      matching: find.text('Série 2'),
    );

    expect(find.text('Treino de hoje'), findsOneWidget);
    expect(find.text('0 de 9 séries'), findsOneWidget);
    expect(tester.widget<FilledButton>(finish).onPressed, isNull);

    await tester.tap(secondSet);
    await tester.pump();
    expect(find.text('1 de 9 séries'), findsOneWidget);
    expect(tester.widget<FilledButton>(finish).onPressed, isNotNull);

    await tester.tap(secondSet);
    await tester.pump();
    expect(find.text('0 de 9 séries'), findsOneWidget);
    expect(tester.widget<FilledButton>(finish).onPressed, isNull);

    await tester.tap(firstSet);
    await tester.tap(secondSet);
    await tester.pump();
    expect(find.text('2 de 9 séries'), findsOneWidget);
    expect(
      find.descendant(of: squat, matching: find.text('2 de 3 séries')),
      findsOneWidget,
    );

    final pushUpSet = find.byTooltip('Flexão de braços, série 1');
    await tester.ensureVisible(pushUpSet);
    await tester.tap(pushUpSet);
    await tester.pump();

    await tester.tap(finish);
    await tester.pumpAndSettle();

    expect(find.text('Resumo do treino'), findsOneWidget);
    await reopenWorkout(tester);

    expect(find.text('Resumo do treino'), findsOneWidget);
    expect(find.text('Treino parcial'), findsOneWidget);
    expect(find.text('3 de 9 séries'), findsOneWidget);
    for (final entry in {
      'Agachamento': '2 de 3 séries',
      'Flexão de braços': '1 de 3 séries',
      'Remada com halteres': '0 de 3 séries',
    }.entries) {
      final card = find.ancestor(
        of: find.text(entry.key),
        matching: find.byType(Card),
      );
      expect(
        find.descendant(of: card, matching: find.text(entry.value)),
        findsOneWidget,
      );
    }
    expect(find.byType(FilterChip), findsNothing);
    expect(finish, findsNothing);
  });
}
