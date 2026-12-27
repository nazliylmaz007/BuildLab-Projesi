import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kariyer_app/giris_screen.dart';
import 'package:kariyer_app/main.dart';
import 'package:kariyer_app/mesajlar_screen.dart';
import 'package:kariyer_app/profil_screen.dart';
import 'package:kariyer_app/yorumlar_ve_begenmeler_screen.dart';

const _secureStorageChannel = MethodChannel(
  'plugins.it_nomads.com/flutter_secure_storage',
);

void main() {
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_secureStorageChannel, (_) async => null);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_secureStorageChannel, null);
  });

  testWidgets('unauthenticated app opens the login screen', (tester) async {
    await tester.pumpWidget(const KariyerApp());
    await tester.pumpAndSettle();

    expect(find.text('Hesabınıza giriş yapın'), findsOneWidget);
  });

  testWidgets('profile settings navigate to account and privacy screens', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ProfilScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Ayarlar'), findsOneWidget);

    await tester.tap(find.text('Hesap Ayarları'));
    await tester.pumpAndSettle();
    expect(find.text('Profili Düzenle'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gizlilik'));
    await tester.pumpAndSettle();
    expect(find.text('Gizlilik'), findsOneWidget);
    expect(find.text('Engellenen Kullanıcılar'), findsOneWidget);
  });

  testWidgets('password reset reports that mail service is not configured', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: GirisScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Şifremi unuttum'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'user@example.com');
    await tester.tap(find.text('Sıfırlama bağlantısı gönder'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'E-posta ile şifre sıfırlama servisi sunucuya bağlanmadı. Lütfen destek ekibine başvurun.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a demo follower can be blocked from their profile options', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: TakipListesiScreen(useDemoData: true)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(PopupMenuButton<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kullanıcıyı Engelle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Engelle'));
    await tester.pumpAndSettle();

    expect(find.text('@selinkaya_02 engellendi.'), findsOneWidget);
  });

  testWidgets('chat header opens the other participant profile', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SohbetScreen(
          userId: '507f1f77bcf86cd799439011',
          adSoyad: 'Ahmet Yılmaz',
          kullaniciAdi: '@ahmetyilmaz',
          unvan: 'Frontend Developer',
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Ahmet Yılmaz'));
    await tester.pumpAndSettle();

    expect(find.text('@ahmetyilmaz'), findsOneWidget);
  });

  testWidgets('comments screen retains shared bottom navigation', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: YorumlarScreen(postId: '507f1f77bcf86cd799439011'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Yorumlar'), findsOneWidget);
  });
}
