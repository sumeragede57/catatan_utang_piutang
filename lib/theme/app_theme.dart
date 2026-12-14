import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.surface,
    required this.textPrimary,
    required this.textSecondary,
    required this.divider,
    required this.pill,
    required this.paidSurface,
    required this.debtForeground,
    required this.debtBackground,
    required this.receivableForeground,
    required this.receivableBackground,
  });

  final Color background;
  final Color surface;
  final Color textPrimary;
  final Color textSecondary;
  final Color divider;
  final Color pill;
  final Color paidSurface;
  final Color debtForeground;
  final Color debtBackground;
  final Color receivableForeground;
  final Color receivableBackground;

  static const AppColors light = AppColors(
    background: Color(0xFFF4F4F4),
    surface: Color(0xFFFFFFFF),
    textPrimary: Color(0xFF111111),
    textSecondary: Color(0xFF737373),
    divider: Color(0xFFEBEBEB),
    pill: Color(0xFFE9E9E9),
    paidSurface: Color(0xFFE8E8E8),
    debtForeground: Color(0xFFB91C1C),
    debtBackground: Color(0xFFFDEEEE),
    receivableForeground: Color(0xFF15803D),
    receivableBackground: Color(0xFFE8F8ED),
  );

  static const AppColors dark = AppColors(
    background: Color(0xFF101010),
    surface: Color(0xFF1C1C1E),
    textPrimary: Color(0xFFFAFAFA),
    textSecondary: Color(0xFFA3A3A3),
    divider: Color(0xFF343434),
    pill: Color(0xFF303030),
    paidSurface: Color(0xFF252525),
    debtForeground: Color(0xFFFCA5A5),
    debtBackground: Color(0xFF3C2222),
    receivableForeground: Color(0xFF86EFAC),
    receivableBackground: Color(0xFF163326),
  );

  @override
  AppColors copyWith({
    Color? background,
    Color? surface,
    Color? textPrimary,
    Color? textSecondary,
    Color? divider,
    Color? pill,
    Color? paidSurface,
    Color? debtForeground,
    Color? debtBackground,
    Color? receivableForeground,
    Color? receivableBackground,
  }) {
    return AppColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      divider: divider ?? this.divider,
      pill: pill ?? this.pill,
      paidSurface: paidSurface ?? this.paidSurface,
      debtForeground: debtForeground ?? this.debtForeground,
      debtBackground: debtBackground ?? this.debtBackground,
      receivableForeground: receivableForeground ?? this.receivableForeground,
      receivableBackground: receivableBackground ?? this.receivableBackground,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) {
      return this;
    }
    return AppColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      pill: Color.lerp(pill, other.pill, t)!,
      paidSurface: Color.lerp(paidSurface, other.paidSurface, t)!,
      debtForeground: Color.lerp(debtForeground, other.debtForeground, t)!,
      debtBackground: Color.lerp(debtBackground, other.debtBackground, t)!,
      receivableForeground: Color.lerp(
        receivableForeground,
        other.receivableForeground,
        t,
      )!,
      receivableBackground: Color.lerp(
        receivableBackground,
        other.receivableBackground,
        t,
      )!,
    );
  }
}

class AppTheme {
  AppTheme._();

  static const Color lightPrimary = Color(0xFF18181B);
  static const Color lightOnPrimary = Color(0xFFFFFFFF);
  static const Color darkPrimary = Color(0xFFFFFFFF);
  static const Color darkOnPrimary = Color(0xFF111111);

  static ThemeData get lightTheme => _buildTheme(
    brightness: Brightness.light,
    primary: lightPrimary,
    onPrimary: lightOnPrimary,
    colors: AppColors.light,
  );

  static ThemeData get darkTheme => _buildTheme(
    brightness: Brightness.dark,
    primary: darkPrimary,
    onPrimary: darkOnPrimary,
    colors: AppColors.dark,
  );

  static SystemUiOverlayStyle systemOverlayStyle(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: isDark
          ? AppColors.dark.background
          : AppColors.light.background,
      systemNavigationBarIconBrightness: isDark
          ? Brightness.light
          : Brightness.dark,
    );
  }

  static AppColors colorsOf(BuildContext context) {
    return Theme.of(context).extension<AppColors>() ??
        (Theme.of(context).brightness == Brightness.dark
            ? AppColors.dark
            : AppColors.light);
  }

  static ThemeData _buildTheme({
    required Brightness brightness,
    required Color primary,
    required Color onPrimary,
    required AppColors colors,
  }) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: primary,
      onPrimary: onPrimary,
      secondary: colors.textSecondary,
      onSecondary: onPrimary,
      error: colors.debtForeground,
      onError: isDark ? const Color(0xFF111111) : const Color(0xFFFFFFFF),
      surface: colors.surface,
      onSurface: colors.textPrimary,
      onSurfaceVariant: colors.textSecondary,
      outline: colors.divider,
      outlineVariant: colors.divider,
      surfaceContainerHighest: colors.pill,
      shadow: Colors.black,
      scrim: Colors.black54,
      inverseSurface: primary,
      onInverseSurface: onPrimary,
      inversePrimary: onPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: 'Roboto',
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colors.background,
      dividerColor: colors.divider,
      extensions: <ThemeExtension<dynamic>>[colors],
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: systemOverlayStyle(brightness),
      ),
      cardTheme: CardThemeData(
        color: colors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: colors.divider),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: TextStyle(
          fontFamily: 'Roboto',
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: colors.textPrimary,
        ),
        contentTextStyle: TextStyle(
          fontFamily: 'Roboto',
          fontSize: 14,
          color: colors.textSecondary,
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: primary,
        headerForegroundColor: onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        dividerColor: colors.divider,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: primary,
        contentTextStyle: TextStyle(
          fontFamily: 'Roboto',
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: onPrimary,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: onPrimary,
        shape: const CircleBorder(),
        elevation: 2,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surface,
        hintStyle: TextStyle(color: colors.textSecondary),
        labelStyle: TextStyle(color: colors.textSecondary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.divider),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.debtForeground),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.debtForeground, width: 1.5),
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: primary,
        selectionColor: primary.withValues(alpha: 0.2),
        selectionHandleColor: primary,
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: primary),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.textPrimary,
          side: BorderSide(color: colors.divider),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }
}

class AppThemeController extends ChangeNotifier {
  AppThemeController({ThemeMode initialMode = ThemeMode.light})
    : _themeMode = initialMode;

  static const String themeModeKey = 'app_theme_mode';
  static const String _lightValue = 'light';
  static const String _darkValue = 'dark';

  ThemeMode _themeMode;
  bool _isSaving = false;

  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;

  Future<void> loadThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(themeModeKey);
    final loadedMode = saved == _darkValue ? ThemeMode.dark : ThemeMode.light;
    if (_themeMode != loadedMode) {
      _themeMode = loadedMode;
      notifyListeners();
    }
  }

  Future<void> toggleThemeMode() async {
    if (_isSaving) {
      return;
    }
    _isSaving = true;
    try {
      final nextMode = isDarkMode ? ThemeMode.light : ThemeMode.dark;
      final prefs = await SharedPreferences.getInstance();
      final saved = await prefs.setString(
        themeModeKey,
        nextMode == ThemeMode.dark ? _darkValue : _lightValue,
      );
      if (saved) {
        _themeMode = nextMode;
        notifyListeners();
      }
    } finally {
      _isSaving = false;
    }
  }
}

class FloatingAppHeader extends StatelessWidget implements PreferredSizeWidget {
  const FloatingAppHeader({
    super.key,
    required this.title,
    required this.isDarkMode,
    required this.onToggleTheme,
    this.showBackButton = false,
    this.onBack,
  });

  final String title;
  final bool isDarkMode;
  final VoidCallback onToggleTheme;
  final bool showBackButton;
  final VoidCallback? onBack;

  @override
  Size get preferredSize => const Size.fromHeight(88);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppTheme.colorsOf(context);
    final isDark = theme.brightness == Brightness.dark;

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: colors.divider),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.24 : 0.05),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              if (showBackButton) ...[
                IconButton(
                  onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                  tooltip: 'Kembali',
                  icon: const Icon(Icons.arrow_back_rounded),
                  color: colors.textPrimary,
                ),
                const SizedBox(width: 4),
              ],
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                key: const Key('theme_toggle_button'),
                onPressed: onToggleTheme,
                tooltip: isDarkMode
                    ? 'Aktifkan mode terang'
                    : 'Aktifkan mode gelap',
                style: IconButton.styleFrom(
                  backgroundColor: colors.pill,
                  foregroundColor: colors.textPrimary,
                ),
                icon: Icon(
                  isDarkMode
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
