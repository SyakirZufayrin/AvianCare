import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aviancare/main.dart';

void main() {
  testWidgets('AvianCare login navigates to dashboard and opens AI popup', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const AvianCareApp());

    expect(find.text('AvianCare'), findsOneWidget);
    expect(find.text('Log In'), findsOneWidget);

    await tester.ensureVisible(find.text('Log In'));
    await tester.tap(find.text('Log In'));
    await tester.pumpAndSettle();

    expect(find.text('Resources'), findsOneWidget);
    expect(find.text('AI Advisor'), findsOneWidget);

    await tester.tap(find.text('AI Advisor'));
    await tester.pumpAndSettle();

    expect(find.text('AI Laying Hen Advisor'), findsOneWidget);
  });

  testWidgets('Compact phone navigation and care tabs', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const AvianCareApp());
    await tester.pumpAndSettle();
    for (final label in [
      'Log In',
      'Monitor',
      'Care',
      'Hygiene',
      'Profile',
      'Home',
    ]) {
      await tester.ensureVisible(find.text(label).first);
      await tester.tap(find.text(label).first);
      await tester.pumpAndSettle();
    }
    expect(find.text('Coop climate'), findsOneWidget);
    final shortcut = find.text('Hygiene').first;
    await tester.ensureVisible(shortcut);
    await tester.pumpAndSettle();
    await tester.tap(shortcut);
    await tester.pumpAndSettle();
    expect(find.text('Ammonia · MQ-137'), findsOneWidget);
  });
}
