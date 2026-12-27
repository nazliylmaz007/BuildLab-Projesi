import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kariyer_app/ayarlar_screen.dart';
import 'package:kariyer_app/app_theme.dart';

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

  testWidgets('color-vision palette updates the app theme', (tester) async {
    addTearDown(() {
      AppColors.selectedPalette.value = AppPalette.light;
    });

    await tester.pumpWidget(
      ValueListenableBuilder<AppPalette>(
        valueListenable: AppColors.selectedPalette,
        builder: (_, palette, _) => MaterialApp(
          theme: AppTheme.themeFor(palette),
          home: const TemaAyarlariScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Deuteranopia için optimize edilmiş'));
    await tester.tap(find.text('Deuteranopia için optimize edilmiş'));
    await tester.pumpAndSettle();

    expect(AppColors.selectedPalette.value, AppPalette.deuteranopia);
    expect(AppColors.anaRenk, const Color(0xFF0072B2));
    expect(AppColors.hataAna, const Color(0xFFD55E00));
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme!.colorScheme.primary, const Color(0xFF0072B2));
  });
}
