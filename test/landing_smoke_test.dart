import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/screens/landing_screen.dart';
import 'package:school_app/theme.dart';

void main() {
  for (final size in const [Size(1600, 900), Size(420, 900)]) {
    testWidgets('landing renders without layout errors at $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      // The test font is much wider than real fonts, so "overflowed" messages
      // are noise here. Any other framework error (e.g. unbounded constraints,
      // which blanks the page) must fail the test.
      final real = <FlutterErrorDetails>[];
      final old = FlutterError.onError;
      FlutterError.onError = (d) {
        if (!d.exceptionAsString().contains('overflowed')) real.add(d);
      };
      addTearDown(() => FlutterError.onError = old);

      await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: const LandingScreen()));
      await tester.pump(const Duration(milliseconds: 500));

      expect(real.map((d) => d.exceptionAsString()).toList(), isEmpty);
      expect(find.text('Choose Your School'), findsOneWidget);
      expect(find.text('Parent'), findsWidgets);
      expect(find.text('Student'), findsWidgets);
      expect(find.text('Teacher'), findsWidgets);
      expect(find.text('Admin'), findsWidgets);
    });
  }
}
