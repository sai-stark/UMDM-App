import 'package:cdot_mdm_app/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('CdotMdmApp launches at welcome screen', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: CdotMdmApp()));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to CDOT UMDM'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);
  });
}
