import 'package:flutter_test/flutter_test.dart';
import 'package:kariyer_app/design_system.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('The shared header opens and returns from an inner screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: labTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: LabHeader(
              title: 'Ana Sayfa',
              actions: [
                LabIconBox(
                  icon: Icons.add,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (context) => Scaffold(
                        body: LabHeader(
                          title: 'Gönderi Oluşturma',
                          onBack: () => Navigator.of(context).pop(),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    expect(find.text('Gönderi Oluşturma'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('Ana Sayfa'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('Light, dark and high contrast themes use distinct surfaces', () {
    final light = labTheme();
    final dark = labTheme(brightness: Brightness.dark);
    final contrast = labTheme(highContrast: true);
    expect(light.scaffoldBackgroundColor, labBackground);
    expect(dark.brightness, Brightness.dark);
    expect(contrast.colorScheme.primary, Colors.black);
  });
}
