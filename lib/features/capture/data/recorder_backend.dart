import 'package:record/record.dart';

/// Backend d'enregistrement brut, isolé pour être testable sans plugin.
///
/// L'implémentation réelle utilise `record` avec un conteneur AAC/M4A,
/// supporté sur Android et iOS (brief §3-4).
abstract class RecorderBackend {
  Future<bool> hasPermission();

  Future<void> start({required String path});

  Future<void> stop();

  Future<void> cancel();

  /// `true` quand le système met la capture en pause (appel, autre app
  /// audio), `false` quand elle reprend.
  Stream<bool> get pausedChanges;

  Future<void> dispose();
}

class RecordRecorderBackend implements RecorderBackend {
  RecordRecorderBackend([AudioRecorder? recorder])
    : _recorder = recorder ?? AudioRecorder();

  final AudioRecorder _recorder;

  /// Une voix n'a pas besoin de stéréo : mono à 64 kbit/s, soit deux fois
  /// moins de place que le réglage par défaut.
  ///
  /// Reprise automatique après une interruption : par défaut, `record`
  /// resterait en pause sans prévenir.
  static const RecordConfig config = RecordConfig(
    encoder: AudioEncoder.aacLc,
    bitRate: 64000,
    numChannels: 1,
    audioInterruption: AudioInterruptionMode.pauseResume,
  );

  @override
  Future<bool> hasPermission() => _recorder.hasPermission();

  @override
  Future<void> start({required String path}) {
    return _recorder.start(config, path: path);
  }

  @override
  Future<void> stop() async {
    await _recorder.stop();
  }

  @override
  Future<void> cancel() => _recorder.cancel();

  @override
  Stream<bool> get pausedChanges => _recorder
      .onStateChanged()
      .map((state) => state == RecordState.pause)
      .distinct();

  @override
  Future<void> dispose() => _recorder.dispose();
}
