import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kariyer_app/kesfet_projeler_screen.dart';
import 'package:kariyer_app/main.dart';

void main() {
  testWidgets('a career role opens its description and matching lab', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: KariyerKesfetScreen()));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cybersecurity Analyst'));
    await tester.pumpAndSettle();

    expect(find.text('Günlükte ne yapar?'), findsOneWidget);
    expect(find.textContaining('savunma ekipleriyle'), findsOneWidget);
    await tester.ensureVisible(find.text('Laboratuvara Katıl'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Laboratuvara Katıl'));
    await tester.pumpAndSettle();

    expect(find.text('Uzmanlık Laboratuvarı'), findsOneWidget);
    expect(find.text('Güvenli log triyajı'), findsOneWidget);
  });

  testWidgets('defensive security lab checks the written triage response', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MeslekLabScreen(roleName: 'Cybersecurity Analyst'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Güvenli log triyajı'), findsOneWidget);
    expect(find.textContaining('gerçek sisteme'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('lab-answer')),
      'Başarısız girişler aynı kaynaktan. Oturumu sonlandırıp log kayıtlarını doğrula.',
    );
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('lab-check')));
    await tester.pumpAndSettle();

    expect(
      find.text('Başarılı! Görev ölçütlerini karşıladın.'),
      findsOneWidget,
    );
  });
}
