import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';

const labBackground = Color(0xFFEBEFF3);
const labSurface = Color(0xFFFAFAFA);
const labInk = Color(0xFF121C2D);
const labMuted = Color(0xFF60738D);
const labBorder = Color(0xFFC5D2E0);
const labBlue = Color(0xFF203D91);
const labTint = Color(0xFFE6EFFB);

class LabThemeController extends ChangeNotifier {
  bool dark = false, contrast = false;
  String mode = 'none';
  ThemeData get theme => labTheme(
    brightness: dark ? Brightness.dark : Brightness.light,
    highContrast: contrast,
    seed: switch (mode) {
      'protanopia' || 'deuteranopia' => const Color(0xFF0072B2),
      'tritanopia' => const Color(0xFFD55E00),
      _ => labBlue,
    },
  );
  void update({bool? dark, bool? contrast, String? mode}) {
    this.dark = dark ?? this.dark;
    this.contrast = contrast ?? this.contrast;
    this.mode = mode ?? this.mode;
    notifyListeners();
  }
}

final labThemeController = LabThemeController();

ThemeData labTheme({
  Brightness brightness = Brightness.light,
  Color seed = labBlue,
  bool highContrast = false,
}) {
  final dark = brightness == Brightness.dark;
  var scheme = ColorScheme.fromSeed(seedColor: seed, brightness: brightness);
  scheme = scheme.copyWith(
    primary: highContrast ? (dark ? Colors.white : Colors.black) : seed,
    onPrimary: highContrast && dark ? Colors.black : Colors.white,
    surface: dark ? const Color(0xFF202B3B) : labSurface,
    onSurface: dark ? Colors.white : labInk,
    outline: highContrast ? (dark ? Colors.white : Colors.black) : labBorder,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: dark ? const Color(0xFF141C29) : labBackground,
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? const Color(0xFF141C29) : labBackground,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: scheme.onSurface,
        fontSize: 19,
        fontWeight: FontWeight.w700,
      ),
    ),
    cardTheme: CardThemeData(
      color: scheme.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outline),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surface,
      hintStyle: const TextStyle(color: labMuted, fontSize: 14),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: scheme.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: scheme.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: scheme.primary, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        minimumSize: const Size(0, 44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: scheme.primary,
        side: BorderSide(color: scheme.outline),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: dark ? const Color(0xFF303D50) : const Color(0xFFE9EEF4),
      selectedColor: scheme.primary,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
  );
}

class LabPanel extends StatelessWidget {
  const LabPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: .12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    );
  }
}

class LabIconBox extends StatelessWidget {
  const LabIconBox({
    super.key,
    required this.icon,
    this.onTap,
    this.tooltip,
    this.size = 40,
  });
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final double size;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final box = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.outline),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(icon, size: 21, color: colors.primary),
    );
    if (onTap == null) return box;
    return Tooltip(
      message: tooltip ?? '',
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: onTap,
        child: box,
      ),
    );
  }
}

class LabHeader extends StatelessWidget {
  const LabHeader({
    super.key,
    required this.title,
    this.onBack,
    this.actions = const [],
  });
  final String title;
  final VoidCallback? onBack;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 9, 16, 10),
    child: Row(
      children: [
        if (onBack != null) ...[
          LabIconBox(icon: Icons.arrow_back, onTap: onBack, tooltip: 'Geri'),
          const SizedBox(width: 12),
        ],
        if ((title == 'Karina' || title == 'Ana Sayfa') && onBack == null) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset('assets/auth/karina_logo.png', width: 34, height: 34),
          ),
          const SizedBox(width: 9),
        ],
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
        for (final action in actions) ...[const SizedBox(width: 8), action],
      ],
    ),
  );
}

class LabAvatar extends StatelessWidget {
  const LabAvatar({
    super.key,
    required this.name,
    this.url = '',
    this.radius = 20,
  });
  final String name, url;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
    final initials = words.isEmpty
        ? '?'
        : words.take(2).map((s) => s.characters.first.toUpperCase()).join();
    final palette = [
      const Color(0xFFDCE9F9),
      const Color(0xFFF8E5D9),
      const Color(0xFFF4DFE9),
      const Color(0xFFDCEFE8),
    ];
    final index = name.codeUnits.fold<int>(0, (a, b) => a + b) % palette.length;
    return CircleAvatar(
      radius: radius,
      backgroundColor: palette[index],
      backgroundImage: url.isEmpty ? null : NetworkImage(url),
      child: url.isEmpty
          ? Text(
              initials,
              style: TextStyle(
                color: labBlue,
                fontWeight: FontWeight.w700,
                fontSize: radius * .75,
              ),
            )
          : null,
    );
  }
}
