import 'package:flutter_test/flutter_test.dart';
import 'package:kariyer_app/app_shell.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Login and registration screens can be opened', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: AuthPage()));
    await tester.pumpAndSettle();
    expect(find.text('Hesabınıza giriş yapın'), findsOneWidget);

    await tester.tap(find.text('Hesabınız yok mu? Kayıt olun'));
    await tester.pumpAndSettle();
    expect(find.text('Hesap oluştur'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'test@example.com');
    await tester.tap(find.text('Devam et'));
    await tester.pumpAndSettle();
    expect(find.text('Şifre oluşturun'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
