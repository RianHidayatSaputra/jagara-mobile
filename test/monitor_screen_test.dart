import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jagara/screens/monitor/monitor_screen.dart';

void main() {
  testWidgets('daily check-in opened as a route has a Material ancestor', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MonitorScreen()),
            ),
            child: const Text('Buka pantau'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Buka pantau'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(tester.takeException(), isNull);
    expect(find.byType(Switch), findsOneWidget);
    expect(find.text('No Material widget found.'), findsNothing);
  });
}
