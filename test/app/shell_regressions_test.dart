import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:murmur/app/appearance.dart';
import 'package:murmur/app/shell.dart';
import 'package:murmur/features/capture/data/recorder_backend.dart';
import 'package:murmur/features/capture/data/recording_service.dart';
import 'package:murmur/features/capture/presentation/capture_controller.dart';
import 'package:murmur/features/capture/presentation/capture_sheet.dart';
import 'package:murmur/features/ideas/data/player_backend.dart';
import 'package:murmur/features/ideas/domain/idea.dart';
import 'package:murmur/features/ideas/domain/idea_repository.dart';
import 'package:murmur/features/ideas/presentation/ideas_controller.dart';
import 'package:murmur/features/ideas/presentation/playback_controller.dart';
import 'package:murmur/features/reminders/data/flutter_reminder_service.dart';
import 'package:murmur/l10n/locale_controller.dart';

/// Repository dont l'insertion échoue (stockage plein, par exemple).
class _FailingInsertRepository implements IdeaRepository {
  _FailingInsertRepository(this.ideas);

  final List<Idea> ideas;

  @override
  Future<void> close() async {}

  @override
  Future<void> deleteById(String id) async {}

  @override
  Future<Idea?> findById(String id) async => null;

  @override
  Future<void> insert(Idea idea) async => throw StateError('stockage plein');

  @override
  Future<List<Idea>> listNewestFirst({int? limit}) async => ideas;

  @override
  Future<void> replaceAll(List<Idea> ideas) async {}

  @override
  Future<void> update(Idea idea) async {}
}

class _RecorderBackend implements RecorderBackend {
  @override
  Stream<bool> get pausedChanges => const Stream.empty();

  @override
  Future<void> cancel() async {}

  @override
  Future<void> dispose() async {}

  @override
  Future<bool> hasPermission() async => true;

  @override
  Future<void> start({required String path}) async {
    File(path).writeAsBytesSync(<int>[0]);
  }

  @override
  Future<void> stop() async {}
}

class _PlayerBackend implements PlayerBackend {
  final StreamController<PlayerStatus> status =
      StreamController<PlayerStatus>.broadcast(sync: true);

  @override
  Future<void> dispose() async {}

  @override
  Future<Duration?> loadFile(String path) async => const Duration(minutes: 1);

  @override
  Future<void> pause() async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> seek(Duration position) async {}

  @override
  Stream<PlayerStatus> statusStream() => status.stream;

  @override
  Future<void> stop() async {}
}

class _ReminderService implements ReminderService {
  @override
  Future<void> cancelReminder(String ideaId) async {}

  @override
  Future<void> dispose() async {}

  @override
  Future<void> init() async {}

  @override
  Future<String?> initialNotificationIdeaId() async => null;

  @override
  Stream<String?> get onNotificationTap => const Stream.empty();

  @override
  Future<Set<int>> pendingNotificationIds() async => <int>{};

  @override
  Future<void> reconcile(Map<String, DateTime> futureByIdea) async {}

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> scheduleReminder({
    required String ideaId,
    required DateTime whenUtc,
  }) async {}
}

void main() {
  late Directory audioDir;
  late _PlayerBackend player;
  late CaptureController capture;

  Future<void> pumpShell(WidgetTester tester, Size size) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    audioDir = Directory.systemTemp.createTempSync('murmur-reg-');
    addTearDown(() => audioDir.deleteSync(recursive: true));
    File('${audioDir.path}/a.m4a').writeAsBytesSync(<int>[1]);
    final repository = _FailingInsertRepository([
      Idea(
        id: 'a',
        createdAtUtc: DateTime.utc(2026, 10, 1),
        updatedAtUtc: DateTime.utc(2026, 10, 1),
        audioFileName: 'a.m4a',
        durationMs: 60000,
        status: IdeaStatus.toReview,
        reminderAtUtc: DateTime.utc(2100),
      ),
    ]);
    player = _PlayerBackend();
    capture = CaptureController(
      RecordingService(
        repository: repository,
        backend: _RecorderBackend(),
        audioDirectoryProvider: () async => audioDir,
      ),
    );
    addTearDown(capture.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: MurmurShell(
          controller: IdeasController(repository),
          capture: capture,
          playback: PlaybackController(player),
          reminders: _ReminderService(),
          audioDir: audioDir,
          safetyDir: audioDir,
          appearance: AppearanceController(store: MemoryThemeModeStore()),
          locale: LocaleController(store: MemoryLocaleStore()),
          highlightedIdeaId: ValueNotifier<String?>(null),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final width in [320.0, 360.0]) {
    testWidgets('aucun débordement à $width px', (tester) async {
      await pumpShell(tester, Size(width, 640));
      expect(tester.takeException(), isNull);

      await tester.tap(find.byIcon(LucideIcons.ellipsis));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Modifier le rappel'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Annuler le rappel'));
      await tester.pumpAndSettle();
      expect(
        tester.getBottomLeft(find.text('Annuler le rappel')).dy,
        lessThan(640),
      );
    });
  }

  testWidgets('la lecture demande une image à chaque progression', (
    tester,
  ) async {
    await pumpShell(tester, const Size(412, 900));
    await tester.runAsync(() async {
      await tester.tap(find.byIcon(LucideIcons.play));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();

    // `pump` ne dessine que si une image est demandée, comme un téléphone.
    for (final seconds in [10, 20, 30]) {
      player.status.add(
        PlayerStatus(
          position: Duration(seconds: seconds),
          duration: const Duration(minutes: 1),
          playing: true,
          buffering: false,
          completed: false,
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(tester.widget<Slider>(find.byType(Slider)).value, seconds * 1000);
    }
  });

  testWidgets('échec de sauvegarde : la feuille reste ouverte et explique', (
    tester,
  ) async {
    await pumpShell(tester, const Size(412, 900));
    await tester.tap(find.byIcon(LucideIcons.mic));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.byIcon(LucideIcons.square));
    // Alterne vraies E/S et horloge factice jusqu'à la fin de la sauvegarde.
    for (var i = 0; i < 10 && capture.state != CaptureState.error; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(capture.state, CaptureState.error);
    await tester.pumpAndSettle();

    expect(find.byType(CaptureSheet), findsOneWidget);
    expect(find.textContaining('Votre audio est conservé'), findsOneWidget);

    await tester.tap(find.text('Fermer'));
    await tester.pumpAndSettle();
    expect(find.byType(CaptureSheet), findsNothing);
  });
}
