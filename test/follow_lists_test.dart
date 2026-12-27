import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kariyer_app/profil_screen.dart';

void main() {
  testWidgets('followers and following tabs show their own lists', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: TakipListesiScreen(useDemoData: true)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dilara Eroğlu'), findsOneWidget);
    await tester.tap(find.text('97 Takip'));
    await tester.pumpAndSettle();

    expect(find.text('Dilara Eroğlu'), findsNothing);
    expect(find.text('Selin Kaya'), findsOneWidget);
    expect(find.text('Takibi Bırak'), findsNWidgets(4));
  });

  testWidgets('a followed profile opens its own follower and following tabs', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: TakipListesiScreen(baslangicSekme: 1, useDemoData: true),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Selin Kaya'));
    await tester.pumpAndSettle();

    expect(find.text('@selinkaya_02'), findsOneWidget);
    await tester.tap(find.text('171'));
    await tester.pumpAndSettle();

    expect(find.text('@selinkaya_02'), findsOneWidget);
    expect(find.text('171 Takip'), findsOneWidget);
  });
}
