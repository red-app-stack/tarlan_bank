import 'package:material_ui/material_ui.dart';
import 'package:tarlan_bank/app/router/glass_page_transition.dart';
import 'package:tarlan_bank/core/theme/app_colors.dart';
import 'package:tarlan_bank/core/theme/app_colors_dark.dart';
import 'package:tarlan_bank/core/theme/app_colors_light.dart';
import 'package:tarlan_bank/core/theme/theme_extension.dart';

class AppTheme {
  static ThemeData lightTheme = _buildAppTheme(
    isDark: false,
    colors: AppColorsLight(),
  );
  static ThemeData darkTheme = _buildAppTheme(
    isDark: true,
    colors: AppColorsDark(),
  );

  static const String _fontFamily = 'Inter';

  static final OutlinedBorder _pill = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(30),
  );
  static const EdgeInsets _btnPadding = EdgeInsets.symmetric(
    vertical: 12.0,
    horizontal: 24.0,
  );
  static const Size _btnMinFull = Size(double.infinity, 36);
  static const Size _iconButtonMin = Size(36, 36);

  // `height`: line box in logical px, applied as height/size since
  // TextStyle.height is a multiple of fontSize (see _display). Null keeps
  // the previous fixed multiplier so outputs are unchanged.

  static TextStyle _display(Color color, {double size = 24, double? height}) =>
      TextStyle(
        fontSize: size,
        height: height == null ? 1.4 : height / size,
        fontWeight: .bold,
        letterSpacing: 0,
        color: color,
      );

  static TextStyle _h1(Color color, {double? height}) => TextStyle(
    fontSize: 24,
    fontWeight: .w600,
    height: height == null ? 1.2 : height / 24,
    letterSpacing: 0,
    color: color,
  );

  static TextStyle _h2(
    Color color, {
    double size = 16,
    FontWeight weight = .w600,
    double? height,
  }) => TextStyle(
    fontSize: size,
    fontWeight: weight,
    height: height == null ? 1.2 : height / size,
    letterSpacing: 0,
    color: color,
  );

  static TextStyle _body(
    Color color, {
    double size = 12,
    FontWeight weight = .w400,
    double? height,
  }) => TextStyle(
    fontSize: size,
    fontWeight: weight,
    height: height == null ? 1.4 : height / size,
    letterSpacing: 0,
    color: color,
  );

  static TextStyle _label(
    Color color, {
    double size = 10,
    FontWeight weight = .w300,
    double? height,
  }) => TextStyle(
    fontSize: size,
    fontWeight: weight,
    height: height == null ? 1.2 : height / size,
    letterSpacing: 0,
    color: color,
  );

  static TextTheme _buildTextTheme(AppColors colors) => TextTheme(
    displayLarge: _display(colors.onSurface, size: 40, height: 48),
    displayMedium: _display(colors.onSurface, size: 32, height: 36),
    displaySmall: _display(colors.onSurface, size: 24, height: 32),
    headlineLarge: _h1(colors.onSurface), // obsolete
    headlineMedium: TextStyle(
      fontSize: 24,
      fontWeight: .w400,
      height: 1.2,
      color: colors.onSurface, // obsolete
    ),
    headlineSmall: TextStyle(
      fontSize: 24,
      fontWeight: .w400,
      height: 1.2,
      color: colors.onSurface, // obsolete
    ),
    titleLarge: _h2(colors.onSurface), // obsolete
    titleMedium: _h2(colors.onSurface), // obsolete
    titleSmall: _h2(colors.onSurface, size: 16, weight: .w400), // obsolete
    bodyLarge: _body(colors.onSurface, size: 16, height: 24, weight: .bold),
    bodyMedium: _body(colors.onSurface, size: 12, height: 16),
    bodySmall: _body(colors.onSurface, size: 12, height: 12, weight: .w300),
    labelLarge: _label(colors.onSurface, size: 16, height: 36, weight: .bold),
    labelMedium: _label(colors.onSurface, size: 12, height: 24),
    labelSmall: _label(colors.onSurfaceVariant, size: 10, height: 16),
  );

  static TextStyle _buttonPrimaryText(Color color) =>
      TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: color);

  static TextStyle _buttonSecondaryText(Color color) =>
      TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: color);

  static WidgetStateProperty<T> _all<T>(T value) =>
      WidgetStateProperty.all<T>(value);

  static WidgetStateProperty<T?> _resolve<T>(T? Function(Set<WidgetState>) f) =>
      WidgetStateProperty.resolveWith<T?>(f);

  static ButtonStyle _elevatedPrimaryStyle(AppColors colors) {
    final primary = colors.primary;
    final onPrimary = colors.onPrimary;
    final outline = colors.outline;
    final outlineVariant = colors.outlineVariant;

    return ButtonStyle(
      shadowColor: WidgetStateProperty.all(
        colors.shadow.withValues(alpha: 0.4),
      ),
      padding: _all(_btnPadding),
      shape: _all(_pill),
      minimumSize: _all(_btnMinFull),
      textStyle: _all(_buttonPrimaryText(onPrimary)),
      backgroundColor: _resolve<Color>((states) {
        if (states.contains(WidgetState.disabled)) return outline;
        if (states.contains(WidgetState.pressed)) {
          return primary.withValues(alpha: 0.85);
        }
        return primary;
      }),
      foregroundColor: _resolve<Color>((states) {
        if (states.contains(WidgetState.disabled)) return outlineVariant;
        return onPrimary;
      }),
      overlayColor: _resolve<Color?>((states) {
        if (states.contains(WidgetState.pressed)) {
          return onPrimary.withValues(alpha: 0.18);
        }
        if (states.contains(WidgetState.hovered)) {
          return onPrimary.withValues(alpha: 0.08);
        }
        return null;
      }),
      elevation: _resolve<double>((states) {
        if (states.contains(WidgetState.pressed)) return 0.0;
        if (states.contains(WidgetState.hovered)) return 8.0;
        return 4.0;
      }),
    );
  }

  static ButtonStyle _outlinedStyle(AppColors colors) => ButtonStyle(
    padding: _all(_btnPadding),
    shape: _all(_pill),
    minimumSize: _all(_btnMinFull),
    side: _resolve<BorderSide>((states) {
      final disabled = states.contains(WidgetState.disabled);
      return BorderSide(
        color: disabled ? colors.outlineVariant : colors.primary,
        width: 1.5,
      );
    }),
    foregroundColor: _resolve<Color>((states) {
      if (states.contains(WidgetState.disabled)) {
        return colors.onSurface.withValues(alpha: 0.38);
      }
      return colors.primary;
    }),
    textStyle: _all(_buttonSecondaryText(colors.primary)),
    overlayColor: _resolve<Color?>((states) {
      if (states.contains(WidgetState.pressed)) {
        return colors.primary.withValues(alpha: 0.06);
      }
      if (states.contains(WidgetState.hovered)) {
        return colors.primary.withValues(alpha: 0.04);
      }
      return null;
    }),
  );

  // Text button: plain label, no background. The ink splash is clipped to a
  // stadium shape, so the pressed/hover hitbox is round.
  static ButtonStyle _textButtonStyle(AppColors colors) => ButtonStyle(
    backgroundColor: _all(Colors.transparent),
    surfaceTintColor: _all(Colors.transparent),
    shadowColor: _all(Colors.transparent),
    elevation: _all(0.0),
    shape: _all(const StadiumBorder()),
    padding: _all(const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0)),
    minimumSize: _all(const Size(0, 36)),
    textStyle: _all(_buttonSecondaryText(colors.primary)),
    foregroundColor: _resolve<Color>((states) {
      if (states.contains(WidgetState.disabled)) {
        return colors.onSurface.withValues(alpha: 0.38);
      }
      return colors.primary;
    }),
    overlayColor: _resolve<Color?>((states) {
      if (states.contains(WidgetState.pressed)) {
        return colors.primary.withValues(alpha: 0.12);
      }
      if (states.contains(WidgetState.focused)) {
        return colors.primary.withValues(alpha: 0.10);
      }
      if (states.contains(WidgetState.hovered)) {
        return colors.primary.withValues(alpha: 0.06);
      }
      return null;
    }),
  );

  static ButtonStyle _filledButtonStyle(AppColors colors) => ButtonStyle(
    backgroundColor: _resolve<Color>((states) {
      if (states.contains(WidgetState.disabled)) {
        return colors.primary.withValues(alpha: 0.18);
      }
      if (states.contains(WidgetState.pressed)) {
        return colors.primary.withValues(alpha: 0.9);
      }
      return colors.primary;
    }),
    foregroundColor: _all(colors.onPrimary),
    minimumSize: _all(const Size(120, 40)),
    padding: _all(const EdgeInsets.symmetric(horizontal: 16)),
    shape: _all(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    textStyle: _all(_buttonSecondaryText(colors.onPrimary)),
  );

  static InputDecorationTheme _inputDecoration(AppColors colors) =>
      InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceContainerLowest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        hintStyle: TextStyle(color: colors.onSurfaceVariant, fontSize: 14),
      );

  static ChipThemeData _chipTheme(AppColors colors) => ChipThemeData(
    backgroundColor: colors.surfaceContainerLow,
    labelStyle: TextStyle(fontSize: 14, color: colors.onSurface),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    secondaryLabelStyle: TextStyle(fontSize: 14, color: colors.onSurface),
  );

  static CardThemeData _cardTheme(AppColors colors) => CardThemeData(
    color: colors.surfaceContainer,
    elevation: 2,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
  );

  static DialogThemeData _dialogTheme(AppColors colors) => DialogThemeData(
    backgroundColor: colors.surface,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    titleTextStyle: TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.bold,
      color: colors.onSurface,
    ),
    contentTextStyle: TextStyle(fontSize: 15, color: colors.onSurface),
  );

  static NavigationBarThemeData _navigationBar(AppColors colors) =>
      NavigationBarThemeData(
        backgroundColor: colors.surface,
        indicatorColor: colors.primary.withValues(alpha: 0.12),
        labelTextStyle: WidgetStateProperty.all(
          TextStyle(fontSize: 12, color: colors.onSurface),
        ),
      );

  static BottomNavigationBarThemeData _bottomNav(AppColors colors) =>
      BottomNavigationBarThemeData(
        backgroundColor: colors.surface,
        selectedItemColor: colors.primary,
        unselectedItemColor: colors.onSurfaceVariant,
      );

  static TabBarThemeData _tabBar(AppColors colors) => TabBarThemeData(
    labelStyle: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: colors.onSurface,
    ),
    unselectedLabelStyle: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w400,
      color: colors.onSurfaceVariant,
    ),
  );

  static SliderThemeData _slider(AppColors colors) => SliderThemeData(
    activeTrackColor: colors.primary,
    inactiveTrackColor: colors.onSurfaceVariant,
    thumbColor: colors.primary,
    overlayColor: colors.primary.withValues(alpha: 0.12),
  );

  static CheckboxThemeData _checkbox(AppColors colors) => CheckboxThemeData(
    fillColor: WidgetStateProperty.resolveWith<Color>((states) {
      if (states.contains(WidgetState.disabled)) {
        return colors.outlineVariant;
      }
      return colors.primary;
    }),
    checkColor: WidgetStateProperty.all(colors.onPrimary),
    overlayColor: WidgetStateProperty.resolveWith<Color>((states) {
      if (states.contains(WidgetState.disabled)) {
        return Colors.transparent;
      }
      return colors.primary.withValues(alpha: 0.1);
    }),
    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    visualDensity: VisualDensity.standard,
  );

  static SwitchThemeData _switch(AppColors colors) => SwitchThemeData(
    thumbColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) {
        return colors.outlineVariant;
      }
      return colors.primary;
    }),
    trackColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) {
        return colors.surfaceContainerLow;
      }
      return colors.primary.withValues(alpha: 0.36);
    }),
  );

  static PopupMenuThemeData _popupMenu(AppColors colors) => PopupMenuThemeData(
    color: colors.surface,
    textStyle: TextStyle(color: colors.onSurface),
  );

  static AppBarTheme _appBar(AppColors colors) => AppBarTheme(
    backgroundColor: colors.primary,
    foregroundColor: colors.onPrimary,
    elevation: 0,
  );

  static ThemeData _buildAppTheme({
    required bool isDark,
    required AppColors colors,
  }) {
    final scheme = ColorScheme(
      brightness: isDark ? Brightness.dark : Brightness.light,
      primary: colors.primary,
      onPrimary: colors.onPrimary,
      primaryContainer: colors.primaryContainer,
      onPrimaryContainer: colors.onPrimaryContainer,
      secondary: colors.secondary,
      onSecondary: colors.onSecondary,
      secondaryContainer: colors.secondaryContainer,
      onSecondaryContainer: colors.onSecondaryContainer,
      tertiary: colors.tertiary,
      onTertiary: colors.onTertiary,
      tertiaryContainer: colors.tertiaryContainer,
      onTertiaryContainer: colors.onTertiaryContainer,
      error: colors.error,
      onError: colors.onError,
      errorContainer: colors.errorContainer,
      onErrorContainer: colors.onErrorContainer,
      surface: colors.surface,
      surfaceDim: colors.surfaceDim,
      surfaceBright: colors.surfaceBright,
      onSurface: colors.onSurface,
      onSurfaceVariant: colors.onSurfaceVariant,
      outline: colors.outline,
      outlineVariant: colors.outlineVariant,
      surfaceContainerLowest: colors.surfaceContainerLowest,
      surfaceContainerLow: colors.surfaceContainerLow,
      surfaceContainer: colors.surfaceContainer,
      surfaceContainerHigh: colors.surfaceContainerHigh,
      surfaceContainerHighest: colors.surfaceContainerHighest,
      inversePrimary: colors.inversePrimary,
      inverseSurface: colors.inverseSurface,
      onInverseSurface: colors.onInverseSurface,
      shadow: colors.shadow,
    );

    return ThemeData(
      brightness: isDark ? Brightness.dark : Brightness.light,
      useMaterial3: true,
      visualDensity: VisualDensity.adaptivePlatformDensity,
      fontFamily: _fontFamily, // applied to every TextTheme
      colorScheme: scheme,
      extensions: [
        Extra(
          // LEGACY text aliases now follow the canonical on-surface colours.
          primaryText: colors.onSurface,
          secondaryText: colors.onSurfaceVariant,
          tertiaryText: colors.tertiaryText,
          // LEGACY aliases now point at the designer scrim gradient.
          backgroundGradientStart: colors.scrimGradientStart,
          backgroundGradientEnd: colors.scrimGradientEnd,
          primaryVariant: colors.primaryVariant,
          // background: colors.background,
          notifications: colors.notifications,
          accentContainer: colors.accentContainer,
          scrimGradientStart: colors.scrimGradientStart,
          scrimGradientEnd: colors.scrimGradientEnd,
          glassTint: colors.glassTint,
          primaryCardBg: colors.primaryCardBg,
          primaryCardFg: colors.primaryCardFg,
          secondaryCardBg: colors.secondaryCardBg,
          secondaryCardFg: colors.secondaryCardFg,
          tertiaryCardBg: colors.tertiaryCardBg,
          tertiaryCardFg: colors.tertiaryCardFg,
          grayCardBg: colors.grayCardBg,
          grayCardFg: colors.grayCardFg,
          yellowCardBg: colors.yellowCardBg,
          yellowCardFg: colors.yellowCardFg,
          purpleCardBg: colors.purpleCardBg,
          purpleCardFg: colors.purpleCardFg,
          goldCardBg: colors.goldCardBg,
          goldCardFg: colors.goldCardFg,
          redCardBg: colors.redCardBg,
          redCardFg: colors.redCardFg,
          positive: const Color(0xFF00C588),
          negative: const Color(0xFFFF6767),
        ),
      ],
      textTheme: _buildTextTheme(colors),
      appBarTheme: _appBar(colors),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: _elevatedPrimaryStyle(colors),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: _outlinedStyle(colors),
      ),
      textButtonTheme: TextButtonThemeData(style: _textButtonStyle(colors)),
      filledButtonTheme: FilledButtonThemeData(
        style: _filledButtonStyle(colors),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: _all(_iconButtonMin),
          shape: _all(const CircleBorder()),
          backgroundColor: _all(Colors.transparent),
          foregroundColor: _all(colors.primary),
          overlayColor: _resolve<Color?>((states) {
            if (states.contains(WidgetState.pressed)) {
              return colors.primary.withValues(alpha: 0.12);
            }
            if (states.contains(WidgetState.hovered)) {
              return colors.primary.withValues(alpha: 0.06);
            }
            return null;
          }),
        ),
      ),
      cardTheme: _cardTheme(colors),
      inputDecorationTheme: _inputDecoration(colors),
      chipTheme: _chipTheme(colors),
      dialogTheme: _dialogTheme(colors),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        modalBackgroundColor: colors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colors.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: colors.inverseSurface,
          borderRadius: BorderRadius.circular(4),
        ),
        textStyle: TextStyle(color: colors.onInverseSurface, fontSize: 12),
      ),
      navigationBarTheme: _navigationBar(colors),
      bottomNavigationBarTheme: _bottomNav(colors),
      tabBarTheme: _tabBar(colors),
      sliderTheme: _slider(colors),
      checkboxTheme: _checkbox(colors),
      switchTheme: _switch(colors),
      popupMenuTheme: _popupMenu(colors),
      scaffoldBackgroundColor: colors.background,
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          for (final p in TargetPlatform.values)
            p: const GlassSafeTransitions(),
        },
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.all(colors.surfaceContainerHigh),
      ),
    );
  }
}
