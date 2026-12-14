import 'package:flutter/material.dart';

extension ColorAlphaExt on Color {
  /// Compatible across Flutter 3.x without using deprecated withOpacity.
  Color alphaPct(double opacity) {
    final alpha = (opacity.clamp(0.0, 1.0) * 255).round();
    return withAlpha(alpha);
  }
}

/// Cool Architectural Silver & Graphite Hi-Fi Hardware Console Palette
class AppColors {
  const AppColors._();

  static const Color bgCanvas = Color(0xFFF2F3F5);
  static const Color bgSurface = Color(0xFFFFFFFF);
  static const Color bgWell = Color(0xFFE6E8EC);
  static const Color hairline = Color(0xFFD8DCE3);

  static const Color inkPrimary = Color(0xFF111317);
  static const Color inkMuted = Color(0xFF525866);

  // Braun / Hi-Fi signal vermilion accent
  static const Color accent = Color(0xFFE6481F);
  static const Color accentSoft = Color(0xFFFBECE8);

  // Reserved strictly for genuine semantic states
  static const Color semanticOk = Color(0xFF15803D);
  static const Color semanticWarning = Color(0xFFB45309);
  static const Color semanticDanger = Color(0xFFB91C1C);
}

/// Strict 3-size body scale (+ exempt displayTitle & brandWordmark)
class AppType {
  const AppType._();

  static const String fontFamily = 'Plus Jakarta Sans';

  // Exempt above-the-fold display & wordmark
  static const TextStyle brandWordmark = TextStyle(
    fontFamily: fontFamily,
    fontSize: 20,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
    color: AppColors.inkPrimary,
    height: 1.2,
  );

  static const TextStyle displayTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 30,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.9,
    color: AppColors.inkPrimary,
    height: 1.12,
  );

  // Body Size 1: Section Headings (20px)
  static const TextStyle heading = TextStyle(
    fontFamily: fontFamily,
    fontSize: 20,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.4,
    color: AppColors.inkPrimary,
    height: 1.25,
  );

  // Body Size 2: Body & List Titles (15px)
  static const TextStyle body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: AppColors.inkPrimary,
    height: 1.45,
  );

  static const TextStyle bodyStrong = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.inkPrimary,
    height: 1.4,
  );

  // Body Size 3: Secondary / Metadata (13px — never < 13px)
  static const TextStyle small = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.inkMuted,
    height: 1.4,
  );

  static const TextStyle smallStrong = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.inkPrimary,
    height: 1.4,
  );

  static TextStyle tabular(TextStyle base) {
    return base.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
}

class AppTheme {
  const AppTheme._();

  static ThemeData get lightTheme {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.bgCanvas,
      colorScheme: const ColorScheme.light(
        primary: AppColors.accent,
        secondary: AppColors.inkPrimary,
        surface: AppColors.bgSurface,
        error: AppColors.semanticDanger,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: AppColors.inkPrimary,
      ),
      textTheme: base.textTheme.apply(
        fontFamily: AppType.fontFamily,
        bodyColor: AppColors.inkPrimary,
        displayColor: AppColors.inkPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.bgCanvas,
        foregroundColor: AppColors.inkPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppType.heading,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.hairline,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.bgSurface,
        hintStyle: AppType.small,
        labelStyle: AppType.small,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.inkPrimary, width: 1.5),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: AppColors.accent,
        inactiveTrackColor: AppColors.hairline,
        thumbColor: AppColors.inkPrimary,
        overlayColor: AppColors.accent.alphaPct(0.14),
        trackHeight: 4,
        tickMarkShape: SliderTickMarkShape.noTickMark,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          return Colors.white;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.accent;
          }
          return AppColors.hairline;
        }),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: Colors.white,
          elevation: 0,
          textStyle: AppType.bodyStrong,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.inkPrimary,
          side: const BorderSide(color: AppColors.hairline),
          textStyle: AppType.bodyStrong,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.accent,
          textStyle: AppType.smallStrong,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.inkPrimary,
        contentTextStyle: AppType.small.copyWith(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }
}

/// Connected non-button segmented selector (zero button walls).
class HardwareSegmentedControl<T> extends StatelessWidget {
  const HardwareSegmentedControl({
    super.key,
    required this.items,
    required this.selected,
    required this.labelBuilder,
    required this.onChanged,
  });

  final List<T> items;
  final T selected;
  final String Function(T item) labelBuilder;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.bgWell,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: items.map((item) {
          final isSelected = item == selected;
          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onChanged(item),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: const Cubic(0.22, 1, 0.36, 1),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                decoration: BoxDecoration(
                  color:
                      isSelected ? AppColors.bgSurface : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: AppColors.inkPrimary.alphaPct(0.06),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ]
                      : const [],
                ),
                child: Text(
                  labelBuilder(item),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: (isSelected ? AppType.smallStrong : AppType.small)
                      .copyWith(
                    color: isSelected
                        ? AppColors.inkPrimary
                        : AppColors.inkMuted,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
