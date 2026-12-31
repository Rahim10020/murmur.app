import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:murmur/app/appearance.dart';
import 'package:murmur/app/shell.dart';
import 'package:murmur/features/backup/data/backup_service.dart';
import 'package:murmur/features/capture/data/recorder_backend.dart';
import 'package:murmur/features/capture/data/recording_service.dart';
import 'package:murmur/features/capture/presentation/capture_controller.dart';
import 'package:murmur/features/capture/presentation/capture_sheet.dart';
import 'package:murmur/features/ideas/data/player_backend.dart';
import 'package:murmur/features/ideas/domain/idea.dart';
import 'package:murmur/features/ideas/domain/idea_repository.dart';
import 'package:murmur/features/ideas/domain/ideas_filter.dart';
import 'package:murmur/features/ideas/presentation/ideas_controller.dart';
import 'package:murmur/features/ideas/presentation/playback_controller.dart';
import 'package:murmur/features/reminders/data/flutter_reminder_service.dart';
import 'package:murmur/features/reminders/presentation/reminder_date_sheet.dart';
import 'package:murmur/l10n/app_strings.dart';
import 'package:murmur/l10n/locale_controller.dart';
import 'package:murmur/shared/services/launch_actions.dart';
import 'package:murmur/shared/widgets/murmur_segments.dart';

class _Repository implements IdeaRepository {
  _Repository(this.ideas);

  List<Idea> ideas;

  @override
  Future<void> close() async {}

  @override
  Future<void> deleteById(String id) async =>
      ideas = ideas.where((idea) => idea.id != id).toList();

  @override
  Future<Idea?> findById(String id) async =>
      ideas.where((idea) => idea.id == id).firstOrNull;

  @override
  Future<void> insert(Idea idea) async => ideas = [idea, ...ideas];

  @override
  Future<List<Idea>> listNewestFirst({int? limit}) async => List.of(ideas);

  @override
  Future<void> replaceAll(List<Idea> ideas) async => this.ideas = ideas;

  @override
  Future<void> update(Idea idea) async =>
      ideas = [for (final other in ideas) other.id == idea.id ? idea : other];
}

class _Recorder implements RecorderBackend {
  int starts = 0;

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
    starts++;
    File(path).writeAsBytesSync(<int>[0]);
  }

  @override
  Future<void> stop() async {}
}

class _Player implements PlayerBackend {
  final StreamController<PlayerStatus> status =
      StreamController<PlayerStatus>.broadcast(sync: true);
  final List<Duration> seeks = <Duration>[];

  @override
  Future<void> dispose() async {}

  @override
  Future<Duration?> loadFile(String path) async => const Duration(minutes: 1);

  @override
  Future<void> pause() async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> seek(Duration position) async => seeks.add(position);

  @override
  Stream<PlayerStatus> statusStream() => status.stream;

  @override
  Future<void> stop() async {}

  void emit(Duration position, {bool completed = false}) => status.add(
    PlayerStatus(
      position: position,
      duration: const Duration(minutes: 1),
      playing: true,
      buffering: false,
      completed: completed,
    ),
  );
}

class _Reminders implements ReminderService {
  final Map<String, DateTime> scheduled = <String, DateTime>{};

  @override
  Future<void> cancelReminder(String ideaId) async => scheduled.remove(ideaId);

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
  }) async => scheduled[ideaId] = whenUtc;
}

Idea _idea(
  String id, {
  int day = 1,
  IdeaStatus status = IdeaStatus.toReview,
  String? title,
}) => Idea(
  id: id,
  createdAtUtc: DateTime.utc(2026, 10, day),
  updatedAtUtc: DateTime.utc(2026, 10, day),
  audioFileName: '$id.m4a',
  durationMs: 60000,
  status: status,
  title: title ?? 'Idée $id',
);

class _App {
  _App(this.tester, List<Idea> ideas) : repository = _Repository(ideas);

  final WidgetTester tester;
  final _Repository repository;
  final Directory audioDir = Directory.systemTemp.createTempSync(
    'murmur-flow-',
  );
  final _Player player = _Player();
  final _Recorder recorder = _Recorder();
  final _Reminders reminders = _Reminders();
  final ValueNotifier<String?> highlighted = ValueNotifier<String?>(null);
  final ValueNotifier<bool> recordRequested = ValueNotifier<bool>(false);
  late final IdeasController ideas = IdeasController(repository);
  late final CaptureController capture = CaptureController(
    RecordingService(
      repository: repository,
      backend: recorder,
      audioDirectoryProvider: () async => audioDir,
    ),
  );

  Future<void> pump() async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 640);
    addTearDown(tester.view.reset);
    addTearDown(() => audioDir.deleteSync(recursive: true));
    addTearDown(capture.dispose);
    for (final idea in repository.ideas) {
      File('${audioDir.path}/${idea.audioFileName}').writeAsBytesSync([1]);
    }
    await tester.pumpWidget(
      MaterialApp(
        home: MurmurShell(
          controller: ideas,
          capture: capture,
          playback: PlaybackController(
            player,
            onCompleted: (id) => ideas.markReviewed(id),
          ),
          reminders: reminders,
          audioDir: audioDir,
          safetyDir: audioDir,
          appearance: AppearanceController(store: MemoryThemeModeStore()),
          locale: LocaleController(store: MemoryLocaleStore()),
          highlightedIdeaId: highlighted,
          recordRequested: recordRequested,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Alterne vraies E/S et horloge factice.
  Future<void> settleIo() async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Finder filter(IdeasFilter filter) => find.descendant(
    of: find.byType(MurmurSegments<IdeasFilter>),
    matching: find.text(const FrStrings().filterLabel(filter)),
  );
}

void main() {
  testWidgets('archiver range vraiment l’idée', (tester) async {
    final app = _App(tester, [_idea('a', day: 2), _idea('b')]);
    await app.pump();

    await app.tap(find.byIcon(LucideIcons.ellipsis).first);
    // Le statut actuel n'est pas proposé.
    expect(find.text('Remettre à revoir'), findsNothing);
    await app.tap(find.text('Archiver'));

    expect(find.text('Idée a'), findsNothing);
    expect(find.text('Idée b'), findsOneWidget);
    expect(find.text('Idée déplacée dans « Rangées »'), findsOneWidget);

    await app.tap(app.filter(IdeasFilter.putAway));
    expect(find.text('Idée a'), findsOneWidget);
    expect(find.textContaining('Archivée'), findsOneWidget);

    await app.tap(app.filter(IdeasFilter.inProgress));
    expect(find.text('Aucune idée en cours'), findsOneWidget);
  });

  testWidgets('notification : ouvre le bon filtre et défile jusqu’à l’idée', (
    tester,
  ) async {
    final app = _App(tester, [
      for (var i = 0; i < 60; i++) _idea('n$i', status: IdeaStatus.inProgress),
    ]);
    await app.pump();
    expect(find.text('Idée n55'), findsNothing);

    app.highlighted.value = 'n55';
    await tester.pumpAndSettle();

    expect(find.text('Idée n55'), findsOneWidget);
    expect(
      tester.getCenter(find.text('Idée n55')).dy,
      inInclusiveRange(0, 560),
    );
  });

  testWidgets('changer d’onglet garde la position de la liste', (tester) async {
    final app = _App(tester, [for (var i = 0; i < 40; i++) _idea('n$i')]);
    await app.pump();
    await tester.drag(find.text('Idée n3'), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.text('Idée n0'), findsNothing);
    final shown = tester
        .widgetList<Text>(find.textContaining('Idée n'))
        .map((text) => text.data)
        .toList();

    await app.tap(find.byIcon(LucideIcons.settings));
    await app.tap(find.byIcon(LucideIcons.audioLines));

    expect(
      tester
          .widgetList<Text>(find.textContaining('Idée n'))
          .map((text) => text.data),
      shown,
    );
  });

  testWidgets('écouter jusqu’au bout sort l’idée de la redécouverte', (
    tester,
  ) async {
    final app = _App(tester, [
      for (final (i, id) in ['d', 'c', 'b', 'a'].indexed) _idea(id, day: 9 - i),
    ]);
    await app.pump();
    await app.tap(find.byIcon(LucideIcons.history));
    expect(find.text('Idée a'), findsOneWidget);
    expect(find.text('Idée d'), findsNothing);

    Future<void> listenTo(int index) async {
      await tester.tap(find.byIcon(LucideIcons.play).at(index));
      await app.settleIo();
    }

    await listenTo(0);
    app.player.emit(const Duration(seconds: 59));
    app.player.emit(const Duration(minutes: 1), completed: true);
    await tester.pumpAndSettle();
    expect((await app.repository.findById('a'))!.lastReviewedAtUtc, isNotNull);
    // Toujours là tant qu'on n'écoute pas autre chose : on peut la rejouer.
    expect(find.text('Idée a'), findsOneWidget);

    await listenTo(1);
    await tester.pumpAndSettle();
    expect(find.text('Idée a'), findsNothing);
    expect(find.text('Idée d'), findsOneWidget);
  });

  testWidgets('le curseur suit le doigt, puis la lecture saute au relâcher', (
    tester,
  ) async {
    final app = _App(tester, [_idea('a')]);
    await app.pump();
    await tester.tap(find.byIcon(LucideIcons.play));
    await app.settleIo();
    double value() => tester.widget<Slider>(find.byType(Slider)).value;

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(Slider)),
    );
    await gesture.moveBy(const Offset(30, 0));
    await tester.pump();
    final dragged = value();
    expect(dragged, greaterThan(30000));
    expect(app.player.seeks, isEmpty);

    // La lecture continue sans reprendre le curseur au doigt.
    app.player.emit(const Duration(seconds: 2));
    await tester.pump();
    await tester.pump();
    expect(value(), dragged);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(app.player.seeks.single.inMilliseconds, dragged.toInt());
    expect(value(), closeTo(dragged, 1));
  });

  testWidgets('après une capture, un titre est proposé sans être demandé', (
    tester,
  ) async {
    final app = _App(tester, [_idea('old', status: IdeaStatus.done)]);
    await app.pump();
    await app.tap(app.filter(IdeasFilter.putAway));

    await tester.tap(find.byIcon(LucideIcons.mic));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byIcon(LucideIcons.square));
    await app.settleIo();

    expect(find.byType(CaptureSheet), findsNothing);
    expect(find.textContaining('Idée du'), findsOneWidget);
    await app.tap(find.text('Donner un titre'));
    await tester.enterText(find.byType(TextFormField), 'Un café flottant');
    await app.tap(find.text('Enregistrer'));
    expect(find.text('Un café flottant'), findsOneWidget);

    // Le message ne reste pas affiché.
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    expect(find.text('Donner un titre'), findsNothing);
  });

  testWidgets(
    'raccourci Android : une seule capture, même demandée deux fois',
    (tester) async {
      final app = _App(tester, []);
      await app.pump();

      for (var i = 0; i < 2; i++) {
        app.recordRequested.value = true;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(CaptureSheet), findsOneWidget);
        expect(app.recordRequested.value, isFalse);
      }
      expect(app.recorder.starts, 1);
    },
  );

  group('LaunchActions', () {
    const channel = MethodChannel(LaunchActions.channelName);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    testWidgets('demande au lancement, puis pendant que l’app tourne', (
      tester,
    ) async {
      messenger.setMockMethodCallHandler(channel, (call) async => true);
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final actions = LaunchActions();
      addTearDown(actions.dispose);
      var requests = 0;
      await actions.listen(() => requests++);
      expect(requests, 1);

      await messenger.handlePlatformMessage(
        LaunchActions.channelName,
        const StandardMethodCodec().encodeMethodCall(
          const MethodCall('record'),
        ),
        (_) {},
      );
      expect(requests, 2);
    });

    testWidgets('sans effet sur une plateforme sans raccourci', (tester) async {
      // Réponse vide = personne n'écoute côté natif.
      messenger.setMockMessageHandler(
        LaunchActions.channelName,
        (_) async => null,
      );
      addTearDown(
        () => messenger.setMockMessageHandler(LaunchActions.channelName, null),
      );
      final actions = LaunchActions();
      addTearDown(actions.dispose);
      await actions.listen(() => fail('aucune demande attendue'));
    });
  });

  group('ReminderDateSheet', () {
    Future<DateTime? Function()> open(
      WidgetTester tester,
      DateTime initial,
    ) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(360, 640);
      addTearDown(tester.view.reset);
      DateTime? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  result = await showModalBottomSheet<DateTime>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => ReminderDateSheet(
                      initial: initial,
                      now: () => DateTime(2026, 12, 30, 10, 2),
                    ),
                  ),
              child: const Text('ouvrir'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('ouvrir'));
      await tester.pumpAndSettle();
      return () => result;
    }

    testWidgets('choisit un jour et une heure, en français', (tester) async {
      final result = await open(tester, DateTime(2026, 12, 31, 9));
      expect(tester.takeException(), isNull);
      expect(find.text('Décembre 2026'), findsOneWidget);
      // Pas de mois passé.
      final back = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, LucideIcons.chevronLeft),
      );
      expect(back.onPressed, isNull);

      await tester.tap(find.byIcon(LucideIcons.chevronRight));
      await tester.pumpAndSettle();
      expect(find.text('Janvier 2027'), findsOneWidget);
      await tester.tap(find.text('4'));
      await tester.ensureVisible(find.byKey(const ValueKey('hour')));
      await tester.pumpAndSettle();
      await tester.drag(
        find.byKey(const ValueKey('hour')),
        const Offset(0, -88),
      );
      await tester.pumpAndSettle();
      final button = find.text('Me rappeler le 04/01 à 11:00');
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(result(), DateTime(2027, 1, 4, 11));
    });

    testWidgets('refuse une heure passée', (tester) async {
      await open(tester, DateTime(2026, 12, 30, 9));
      expect(find.text('Heure déjà passée'), findsOneWidget);
    });
  });

  test('copie de sécurité : la plus récente qui contient des idées', () async {
    final dir = Directory.systemTemp.createTempSync('murmur-safe-');
    addTearDown(() => dir.deleteSync(recursive: true));
    const service = BackupService();
    expect(await service.latestSafetyBackup(dir), isNull);

    final audio = Directory('${dir.path}/audio')..createSync();
    // Aléatoire : un audio ne se compresse pas.
    final random = Random(1);
    File(
      '${audio.path}/a.m4a',
    ).writeAsBytesSync(List<int>.generate(4096, (_) => random.nextInt(256)));
    final full = await service.createSafetyBackup(
      ideas: [_idea('a')],
      audioDir: audio,
      safetyDir: dir,
    );
    await Future<void>.delayed(const Duration(milliseconds: 5));
    // Restaurer sur une app vide laisse une copie vide, à ne pas proposer.
    await service.createSafetyBackup(
      ideas: const [],
      audioDir: audio,
      safetyDir: dir,
    );
    expect((await service.latestSafetyBackup(dir))!.path, full.path);
  });
}
