import 'package:flutter_test/flutter_test.dart';
import 'package:kariyer_app/app_shell.dart';
import 'package:kariyer_app/design_system.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Post composer advances and returns between steps', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: labTheme(), home: const CreatePostPage()),
    );
    expect(find.text('Yeni Gönderi'), findsOneWidget);
    await tester.tap(find.text('İleri').last);
    await tester.pumpAndSettle();
    expect(find.text('Fotoğraf Düzenleme'), findsOneWidget);
    await tester.tap(find.text('İleri').last);
    await tester.pumpAndSettle();
    expect(find.text('Gönderi Paylaşma'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('Fotoğraf Düzenleme'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
