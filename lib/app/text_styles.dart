import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Styles de texte explicites (famille + graisse visibles dans le code).
///
/// Correspondance avec les polices embarquées (voir `pubspec.yaml`) :
/// - w400 → Montserrat Regular (paragraphes) ;
/// - w500 → Montserrat Medium (titres, labels) ;
/// - w700 → Montserrat Bold.
class MurmurTextStyles {
  const MurmurTextStyles._();

  /// Paragraphes et messages courants : Montserrat Regular explicite.
  static const TextStyle paragraph = TextStyle(
    fontFamily: MurmurTheme.fontFamily,
    fontWeight: FontWeight.w400,
    fontSize: 16,
    height: 1.5,
  );

  /// Petits textes secondaires : Montserrat Regular explicite.
  static const TextStyle caption = TextStyle(
    fontFamily: MurmurTheme.fontFamily,
    fontWeight: FontWeight.w400,
    fontSize: 13,
    height: 1.4,
  );

  /// Titres de section : Montserrat Medium explicite.
  static const TextStyle sectionTitle = TextStyle(
    fontFamily: MurmurTheme.fontFamily,
    fontWeight: FontWeight.w500,
    fontSize: 24,
  );

  /// Labels de bouton : Montserrat Medium explicite.
  static const TextStyle buttonLabel = TextStyle(
    fontFamily: MurmurTheme.fontFamily,
    fontWeight: FontWeight.w500,
    fontSize: 16,
  );
}
