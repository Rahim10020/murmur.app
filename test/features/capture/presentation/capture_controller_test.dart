import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:murmur/features/capture/data/recorder_backend.dart';
import 'package:murmur/features/capture/data/recording_service.dart';
import 'package:murmur/features/capture/presentation/capture_controller.dart';
import 'package:murmur/features/ideas/data/idea_database.dart';
import 'package:murmur/features/ideas/data/sqflite_idea_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class FakeRecorderBackend implements RecorderBackend {
  FakeRecorderBackend({this.permissionGranted = true});

  bool permissionGranted;

  @override
  Stream<bool> get pausedChanges => const Stream.empty();

  @override
  Future<void> cancel() async {}

  @override
  Future<void> dispose() async {}

  @override
  Future<bool> hasPermission() async => permissionGranted;

  @override
  Future<void> start({required String path}) async {
    await File(path).writeAsBytes(<int>[0]);
  }

  @override
  Future<void> stop() async {}
}

/// Backend lent : simule la demande de permission + init recorder (~600ms).
class SlowRecorderBackend implements RecorderBackend {
  /// Micro réellement ouvert.
  bool running = false;
  @override
  Stream<bool> get pausedChanges => const Stream.empty();

  @override
  Future<void> cancel() async => running = false;

  @override
  Future<void> dispose() async {}

  @override
  Future<bool> hasPermission() async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    return true;
  }

  @override
  Future<void> start({required String path}) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await File(path).writeAsBytes(<int>[0]);
    running = true;
  }

  @override
  Future<void> stop() async => running = false;
}

Future<RecordingService> _service({bool permissionGranted = true}) async {
  final db = await IdeaDatabase.open(path: inMemoryDatabasePath);
  final audioDir = await Directory.systemTemp.createTemp('murmur-cap-');
  final service = RecordingService(
    repository: SqfliteIdeaRepository(db),
    backend: FakeRecorderBackend(permissionGranted: permissionGranted),
    audioDirectoryProvider: () async => audioDir,
  );
  addTearDown(() async {
    await db.close();
    if (await audioDir.exists()) await audioDir.delete(recursive: true);
  });
  return service;
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('CaptureController', () {
    test(
      'start -> stopAndSave : recording puis idle, onSaved appelé',
      () async {
        final service = await _service();
        var savedCalls = 0;
        final controller = CaptureController(
          service,
          onSaved: () async {
            savedCalls++;
          },
        );
        addTearDown(controller.dispose);

        await controller.start();
        expect(controller.state, CaptureState.recording);

        await controller.stopAndSave();
        expect(controller.state, CaptureState.idle);
        expect(savedCalls, 1);
      },
    );

    test('permission refusée : état dédié + message', () async {
      final service = await _service(permissionGranted: false);
      final controller = CaptureController(service);
      addTearDown(controller.dispose);

      await controller.start();
      expect(controller.state, CaptureState.permissionDenied);
      expect(controller.errorMessage, isNotNull);
    });

    test('double start ignoré sans crash', () async {
      final service = await _service();
      final controller = CaptureController(service);
      addTearDown(controller.dispose);

      await controller.start();
      await controller.start();
      expect(controller.state, CaptureState.recording);
      await controller.discard();
      expect(controller.state, CaptureState.idle);
    });

    test('stop sans recording : sans effet', () async {
      final service = await _service();
      final controller = CaptureController(service);
      addTearDown(controller.dispose);

      await controller.stopAndSave();
      expect(controller.state, CaptureState.idle);
    });

    test('le compteur bouge même pendant le démarrage lent', () async {
      final db = await IdeaDatabase.open(path: inMemoryDatabasePath);
      final audioDir = await Directory.systemTemp.createTemp('murmur-cap-');
      final service = RecordingService(
        repository: SqfliteIdeaRepository(db),
        backend: SlowRecorderBackend(),
        audioDirectoryProvider: () async => audioDir,
      );
      addTearDown(() async {
        await db.close();
        if (await audioDir.exists()) await audioDir.delete(recursive: true);
      });
      final controller = CaptureController(service);
      addTearDown(controller.dispose);

      final starting = controller.start();
      // Pendant que le backend initialise (permission + recorder), le
      // compteur piloté par le controller doit déjà avancer.
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(controller.state, CaptureState.recording);
      expect(
        controller.elapsed.inMilliseconds,
        greaterThanOrEqualTo(300),
        reason: 'le décompte doit démarrer au tap, pas après le backend',
      );
      await starting;
      expect(controller.state, CaptureState.recording);
      await controller.discard();
    });

    group('arrêt ou abandon pendant le démarrage', () {
      late SlowRecorderBackend backend;
      late CaptureController controller;
      late SqfliteIdeaRepository repository;

      setUp(() async {
        final db = await IdeaDatabase.open(path: inMemoryDatabasePath);
        final audioDir = await Directory.systemTemp.createTemp('murmur-cap-');
        backend = SlowRecorderBackend();
        repository = SqfliteIdeaRepository(db);
        controller = CaptureController(
          RecordingService(
            repository: repository,
            backend: backend,
            audioDirectoryProvider: () async => audioDir,
          ),
        );
        addTearDown(() async {
          controller.dispose();
          await db.close();
          await audioDir.delete(recursive: true);
        });
      });

      test('arrêter garde l’idée et ferme le micro', () async {
        final starting = controller.start();
        await controller.stopAndSave();
        await starting;

        expect(controller.state, CaptureState.idle);
        expect(backend.running, isFalse);
        expect(await repository.listNewestFirst(), hasLength(1));
      });

      test('abandonner ferme le micro et laisse recapturer', () async {
        final starting = controller.start();
        await controller.discard();
        await starting;

        expect(backend.running, isFalse);
        expect(await repository.listNewestFirst(), isEmpty);

        await controller.start();
        expect(controller.state, CaptureState.recording);
        await controller.discard();
      });
    });

    test('notifie les listeners pendant le recording', () async {
      final service = await _service();
      final controller = CaptureController(service);
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      await controller.start();
      await Future<void>.delayed(const Duration(milliseconds: 1100));

      expect(notifications, greaterThanOrEqualTo(3));
      await controller.discard();
    });
  });
}
