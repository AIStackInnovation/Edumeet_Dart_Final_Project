import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:edumeet/widgets/app_button.dart';
import 'package:edumeet/widgets/app_input.dart';

void main() {
  group('AppButton Widget Tests', () {
    testWidgets('renders children correctly', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AppButton(
              child: Text('Test Button'),
            ),
          ),
        ),
      );

      expect(find.text('Test Button'), findsOneWidget);
    });

    testWidgets('triggers onPressed callback', (WidgetTester tester) async {
      bool pressed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppButton(
              onPressed: () => pressed = true,
              child: const Text('Tap Me'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Tap Me'));
      await tester.pump();

      expect(pressed, true);
    });
  });

  group('AppInput Widget Tests', () {
    testWidgets('renders input field with placeholder', (WidgetTester tester) async {
      final controller = TextEditingController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppInput(
              controller: controller,
              hint: 'Enter name',
            ),
          ),
        ),
      );

      expect(find.text('Enter name'), findsOneWidget);
    });
  });
}
