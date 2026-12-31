import 'package:flutter/services.dart';

/// Raccourci « Enregistrer » d'Android (appui long sur l'icône, tuile des
/// réglages rapides). Côté natif : `MainActivity` et `RecordTileService`.
class LaunchActions {
  LaunchActions({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'com.murmur.app/launch';

  final MethodChannel _channel;

  /// Appelle [onRecord] pour chaque raccourci reçu, y compris celui qui a
  /// ouvert l'app. Sans effet sur les plateformes sans raccourci.
  Future<void> listen(void Function() onRecord) async {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'record') onRecord();
    });
    try {
      final requested = await _channel.invokeMethod<bool>('takeRecordRequest');
      if (requested ?? false) onRecord();
    } on MissingPluginException {
      // Pas de raccourci sur cette plateforme.
    } on PlatformException {
      // Le raccourci échoue, l'app reste utilisable.
    }
  }

  void dispose() => _channel.setMethodCallHandler(null);
}
