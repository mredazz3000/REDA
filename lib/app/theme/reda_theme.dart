import 'package:material_ui/material_ui.dart';

/// هوية REDA البصرية: أخضر زمردي داكن، ذهبي للعناصر المهمة، وخط عربي واضح.
class RedaColors {
  const RedaColors._();

  static const Color bg = Color(0xFF06211A);
  static const Color bgTop = Color(0xFF0A2A21);
  static const Color bgDeep = Color(0xFF04160F);
  static const Color card = Color(0xFF0C2B22);
  static const Color cardAlt = Color(0xFF0A251E);
  static const Color green = Color(0xFF0E7A5F);
  static const Color greenDeep = Color(0xFF0A4F3E);
  static const Color gold = Color(0xFFD9B45B);
  static const Color goldBright = Color(0xFFF1D693);
  static const Color goldDeep = Color(0xFFA8853F);
  static const Color ink = Color(0xFFE8F2EE);
  static const Color muted = Color(0xFF8FB3A6);
  static const Color danger = Color(0xFFFFC9C2);
  static const Color dangerBg = Color(0xFF3A1B18);
  static const Color success = Color(0xFF46C295);
}

/// لون النص فوق الذهبي.
const Color kOnGold = Color(0xFF1A1204);

/// اسم عائلة الخط العربي المستخدم في الواجهة كلها.
const String kRedaFont = 'Tajawal';

ThemeData buildRedaTheme() {
  const ColorScheme scheme = ColorScheme.dark(
    primary: RedaColors.gold,
    onPrimary: kOnGold,
    secondary: RedaColors.green,
    onSecondary: RedaColors.ink,
    surface: RedaColors.card,
    onSurface: RedaColors.ink,
    error: RedaColors.danger,
    onError: Color(0xFF2A0B08),
  );

  final TextTheme text = ThemeData.dark().textTheme.apply(
        fontFamily: kRedaFont,
        bodyColor: RedaColors.ink,
        displayColor: RedaColors.ink,
      );

  return ThemeData(
    useMaterial3: true,
    fontFamily: kRedaFont,
    colorScheme: scheme,
    scaffoldBackgroundColor: RedaColors.bg,
    canvasColor: RedaColors.bg,
    textTheme: text,
    dividerColor: Colors.white24,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      foregroundColor: RedaColors.ink,
      iconTheme: IconThemeData(color: RedaColors.ink),
      titleTextStyle: TextStyle(
        fontFamily: kRedaFont,
        color: RedaColors.ink,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: RedaColors.cardAlt,
      contentTextStyle: TextStyle(fontFamily: kRedaFont, color: RedaColors.ink),
      behavior: SnackBarBehavior.floating,
    ),
    dialogTheme: const DialogThemeData(backgroundColor: RedaColors.card),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: RedaColors.card),
  );
}
