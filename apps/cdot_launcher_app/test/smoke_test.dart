import 'package:cdot_launcher/cdot_launcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Launcher standalone boots to home', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: LauncherHomeScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(LauncherHomeScreen), findsOneWidget);
  });
}
