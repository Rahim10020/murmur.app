import 'package:material_ui/material_ui.dart';

/// Palette Murmur — couleurs unies uniquement, aucun dégradé.
///
/// - [primary] : fond des actions principales seulement, jamais en texte.
/// - [ink] : texte en mode clair, fond de l'app en mode sombre,
///   fond des boutons secondaires en mode clair.
/// - [paper] : texte en mode sombre.
/// - [secondaryDark] : nuance adoucie pour le fond des boutons
///   secondaires en mode sombre.
class MurmurColors {
  const MurmurColors._();

  static const Color primary = Color(0xFFFFE01B);
  static const Color ink = Color(0xFF171717);
  static const Color paper = Color(0xFFFFFFFF);
  static const Color secondaryDark = Color(0xFF2E2E2E);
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

  static ThemeData light() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: MurmurColors.primary,
          brightness: Brightness.light,
        ).copyWith(
          primary: MurmurColors.primary,
          onPrimary: MurmurColors.ink,
          surface: MurmurColors.paper,
          onSurface: MurmurColors.ink,
        );
    return ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      textTheme: _titles,
      listTileTheme: const ListTileThemeData(
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontWeight: FontWeight.w500,
          fontSize: 16,
          color: MurmurColors.ink,
        ),
      ),
      colorScheme: scheme,
      scaffoldBackgroundColor: MurmurColors.paper,
      appBarTheme: const AppBarTheme(
        backgroundColor: MurmurColors.paper,
        foregroundColor: MurmurColors.ink,
        elevation: 0,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: MurmurColors.primary,
        foregroundColor: MurmurColors.ink,
      ),
      // Le jaune primary est interdit en texte : le curseur, les poignées
      // de sélection et le soulignement actif suivent la couleur de texte
      // (encre en clair, blanc en sombre).
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: MurmurColors.ink,
        selectionHandleColor: MurmurColors.ink,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        focusedBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: MurmurColors.ink, width: 2),
        ),
      ),
    );
  }

  static ThemeData dark() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: MurmurColors.primary,
          brightness: Brightness.dark,
        ).copyWith(
          primary: MurmurColors.primary,
          onPrimary: MurmurColors.ink,
          surface: MurmurColors.ink,
          onSurface: MurmurColors.paper,
        );
    return ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      textTheme: _titles,
      listTileTheme: const ListTileThemeData(
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontWeight: FontWeight.w500,
          fontSize: 16,
          color: MurmurColors.paper,
        ),
      ),
      colorScheme: scheme,
      scaffoldBackgroundColor: MurmurColors.ink,
      appBarTheme: const AppBarTheme(
        backgroundColor: MurmurColors.ink,
        foregroundColor: MurmurColors.paper,
        elevation: 0,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: MurmurColors.primary,
        foregroundColor: MurmurColors.ink,
      ),
      // Le jaune primary est interdit en texte : le curseur, les poignées
      // de sélection et le soulignement actif suivent la couleur de texte
      // (encre en clair, blanc en sombre).
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: MurmurColors.paper,
        selectionHandleColor: MurmurColors.paper,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        focusedBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: MurmurColors.paper, width: 2),
        ),
      ),
    );
  }
}
