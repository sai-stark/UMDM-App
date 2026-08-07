// Regression cover for Home's persistent header. It must be present from the
// first frame (Home had none at all), name the screen, and carry freshness —
// which moved up here from the masthead so the fact is not stated twice.
import 'package:cdot_companion_features/src/home/widgets/briefing.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget wrap({String? freshness, bool stale = false, double topInset = 48}) {
    return MaterialApp(
      theme: AppTheme.light(),
      home: MediaQuery(
        data: MediaQueryData(padding: EdgeInsets.only(top: topInset)),
        child: Scaffold(
          body: BriefingHeader(
            title: 'Home',
            freshness: freshness,
            stale: stale,
          ),
        ),
      ),
    );
  }

  testWidgets('names the screen and its freshness', (tester) async {
    await tester.pumpWidget(wrap(freshness: 'synced 4 min ago'));
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('synced 4 min ago'), findsOneWidget);
  });

  testWidgets('absorbs the status bar inset itself', (tester) async {
    await tester.pumpWidget(wrap(freshness: 'synced 4 min ago'));
    final double tall = tester.getSize(find.byType(BriefingHeader)).height;

    await tester.pumpWidget(wrap(freshness: 'synced 4 min ago', topInset: 0));
    final double flat = tester.getSize(find.byType(BriefingHeader)).height;

    // The header must grow by exactly the inset, which is what lets it paint
    // up behind the clock instead of starting below it.
    expect(tall - flat, 48);
  });

  testWidgets('survives having no freshness yet', (tester) async {
    await tester.pumpWidget(wrap());
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('stale freshness is not carried by colour alone', (tester) async {
    await tester.pumpWidget(wrap(freshness: 'synced 3 days ago', stale: true));
    final Text t = tester.widget(find.text('synced 3 days ago'));
    expect(t.style?.fontWeight, FontWeight.w700);
  });
}
