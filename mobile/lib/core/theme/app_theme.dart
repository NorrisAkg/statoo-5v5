import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  /// Status bar painted with the header color so both read as a single block.
  static SystemUiOverlayStyle headerOverlayStyle(AppColorsExtension colors) {
    final isDarkHeader =
        ThemeData.estimateBrightnessForColor(colors.header) == Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: colors.header,
      statusBarIconBrightness:
          isDarkHeader ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDarkHeader ? Brightness.dark : Brightness.light,
    );
  }

  static InputDecorationTheme _inputDecorationTheme(AppColorsExtension colors) {
    final baseBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: colors.background700),
    );
    return InputDecorationTheme(
      filled: true,
      fillColor: colors.background800,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: baseBorder,
      enabledBorder: baseBorder,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colors.primary500, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colors.danger, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colors.danger, width: 2),
      ),
      hintStyle: TextStyle(color: colors.foreground400, fontSize: 14),
    );
  }

  static TextTheme _textTheme(TextTheme base, AppColorsExtension colors) {
    return GoogleFonts.poppinsTextTheme(base).copyWith(
      headlineSmall: GoogleFonts.poppins(
        color: colors.foreground50,
        fontSize: 20,
        fontWeight: FontWeight.w700,
      ),
      titleLarge: GoogleFonts.poppins(
        color: colors.foreground50,
        fontSize: 22,
        fontWeight: FontWeight.bold,
      ),
      titleMedium: GoogleFonts.poppins(
        color: colors.foreground50,
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
      titleSmall: GoogleFonts.poppins(
        color: colors.foreground50,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: GoogleFonts.poppins(color: colors.foreground50, fontSize: 16),
      bodyMedium: GoogleFonts.poppins(color: colors.foreground50, fontSize: 14),
      bodySmall: GoogleFonts.poppins(color: colors.foreground400, fontSize: 12),
      labelLarge: GoogleFonts.poppins(
        color: colors.foreground50,
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
      labelMedium: GoogleFonts.poppins(
        color: colors.foreground400,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      labelSmall: GoogleFonts.poppins(
        color: colors.foreground400,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  /// For screens whose app bar is transparent over the page background.
  static SystemUiOverlayStyle pageOverlayStyle(Brightness brightness) => SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: brightness == Brightness.dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: brightness,
      );

  static ThemeData get darkTheme {
    final base = ThemeData.dark();
    const colors = AppColors.dark;
    return base.copyWith(
      scaffoldBackgroundColor: colors.background950,
      primaryColor: colors.primary500,
      colorScheme: ColorScheme.dark(
        primary: colors.primary500,
        secondary: colors.secondary500,
        surface: colors.background900,
        error: colors.danger,
        onPrimary: AppColors.onPrimaryDark,
        onSurface: colors.foreground50,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.header,
        foregroundColor: colors.onHeader,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        iconTheme: IconThemeData(color: colors.onHeader),
        actionsIconTheme: IconThemeData(color: colors.onHeader),
        systemOverlayStyle: headerOverlayStyle(colors),
        titleTextStyle: GoogleFonts.poppins(
          color: colors.onHeader,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: colors.background900,
        surfaceTintColor: Colors.transparent,
        iconColor: colors.foreground50,
      ),
      inputDecorationTheme: _inputDecorationTheme(colors),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.background900,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: colors.background700),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.background900,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      extensions: [colors],
      textTheme: _textTheme(base.textTheme, colors),
    );
  }

  static ThemeData get lightTheme {
    final base = ThemeData.light();
    const colors = AppColors.light;
    return base.copyWith(
      scaffoldBackgroundColor: colors.background950,
      primaryColor: colors.primary500,
      colorScheme: ColorScheme.light(
        primary: colors.primary500,
        secondary: colors.secondary500,
        surface: colors.background900,
        error: colors.danger,
        onSurface: colors.foreground50,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.header,
        foregroundColor: colors.onHeader,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        iconTheme: IconThemeData(color: colors.onHeader),
        actionsIconTheme: IconThemeData(color: colors.onHeader),
        systemOverlayStyle: headerOverlayStyle(colors),
        titleTextStyle: GoogleFonts.poppins(
          color: colors.onHeader,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: colors.background900,
        surfaceTintColor: Colors.transparent,
        iconColor: colors.foreground50,
      ),
      inputDecorationTheme: _inputDecorationTheme(colors),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.background900,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: colors.background700),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.background900,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      extensions: [colors],
      textTheme: _textTheme(base.textTheme, colors),
    );
  }
}
