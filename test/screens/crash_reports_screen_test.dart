import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextcolor/screens/crash_reports_screen.dart';

void main() {
  for (final (label, expected) in [
    ('Send crash reports', true),
    ("Don't send", false),
  ]) {
    testWidgets('"$label" answers $expected', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final answers = <bool>[];
      await tester.pumpWidget(MaterialApp(
          home: CrashReportsScreen(onChoice: (a) async => answers.add(a))));
      expect(answers, isEmpty);
      final button = find.widgetWithText(OutlinedButton, label);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();
      expect(answers, [expected]);
    });
  }
}
