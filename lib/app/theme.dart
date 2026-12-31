import 'package:material_ui/material_ui.dart';

/// Palette Murmur — couleurs unies uniquement, aucun dégradé.
///
/// - [primary] : fond des actions principales seulement, jamais en texte.
/// - [ink] : texte en mode clair, fond de l'app en mode sombre,
///   fond des boutons secondaires en mode clair.
/// - [paper] : texte en mode sombre.
/// - [secondaryDark] : nuance adoucie pour le fond des boutons
///   secondaires en mode sombre ;
/// - [mutedInk], [mutedPaper] : textes secondaires en clair et en sombre.
class MurmurColors {
  const MurmurColors._();

  static const Color primary = Color(0xFFFFE01B);
  static const Color ink = Color(0xFF171717);
  static const Color paper = Color(0xFFFFFFFF);
  static const Color secondaryDark = Color(0xFF2E2E2E);
  static const Color mutedInk = Color(0xFF5C5C5C);
  static const Color mutedPaper = Color(0xFFBDBDBD);
}

/// Thème applicatif : police Montserrat, couleurs unies.
///
/// Correspondance graisses (voir `pubspec.yaml` et `MurmurTextStyles`) :
/// Regular 400 = paragraphes, Medium 500 = titres/labels, Bold 700.
class MurmurTheme {
  const MurmurTheme._();

  static const String fontFamily = 'Montserrat';

  /// Titres de page, de fenêtre et compteur en Medium : Material les met en
  /// Regular par défaut.
  static const TextTheme _titles = TextTheme(
    displaySmall: TextStyle(fontWeight: FontWeight.w500),
    headlineSmall: TextStyle(fontWeight: FontWeight.w500),
    titleLarge: TextStyle(fontWeight: FontWeight.w500),
  );

  static ThemeData light() => _theme(
    brightness: Brightness.light,
    background: MurmurColors.paper,
    foreground: MurmurColors.ink,
    muted: MurmurColors.mutedInk,
  );

  static ThemeData dark() => _theme(
    brightness: Brightness.dark,
    background: MurmurColors.ink,
    foreground: MurmurColors.paper,
    muted: MurmurColors.mutedPaper,
  );

  static ThemeData _theme({
    required Brightness brightness,
    required Color background,
    required Color foreground,
    required Color muted,
  }) {
    final faint = foreground.withValues(alpha: 0.12);
    // Material calcule des crèmes et des bruns à partir du jaune : chaque
    // surface est ramenée aux couleurs de la palette.
    final scheme =
        ColorScheme.fromSeed(
          seedColor: MurmurColors.primary,
          brightness: brightness,
        ).copyWith(
          primary: MurmurColors.primary,
          onPrimary: MurmurColors.ink,
          surface: background,
          onSurface: foreground,
          onSurfaceVariant: muted,
          surfaceTint: Colors.transparent,
          surfaceContainerLowest: background,
          surfaceContainerLow: background,
          surfaceContainer: background,
          surfaceContainerHigh: background,
          surfaceContainerHighest: background,
          outline: foreground,
          outlineVariant: faint,
          inverseSurface: foreground,
          onInverseSurface: background,
        );
    return ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      textTheme: _titles,
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.only(left: 8, right: 4),
        horizontalTitleGap: 8,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontWeight: FontWeight.w500,
          fontSize: 16,
          color: foreground,
        ),
      ),
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: foreground,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: MurmurColors.primary,
        foregroundColor: MurmurColors.ink,
      ),
      sliderTheme: SliderThemeData(inactiveTrackColor: faint),
      // Le jaune primary est interdit en texte : le curseur, les poignées
      // de sélection, le soulignement actif et l'action des messages suivent
      // la couleur de texte (encre en clair, blanc en sombre).
      snackBarTheme: SnackBarThemeData(
        actionTextColor: background,
        // Message et action sur la même ligne.
        actionOverflowThreshold: 1,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: foreground,
        selectionHandleColor: foreground,
      ),
      inputDecorationTheme: InputDecorationTheme(
        focusedBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: foreground, width: 2),
        ),
      ),
    );
  }
}
