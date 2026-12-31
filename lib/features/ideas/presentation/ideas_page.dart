import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:lucide_flutter/lucide_flutter.dart';

import '../../../app/text_styles.dart';
import '../../../l10n/strings_scope.dart';
import '../../../shared/widgets/murmur_button.dart';
import '../../../shared/widgets/murmur_segments.dart';
import '../../reminders/data/flutter_reminder_service.dart';
import '../../reminders/presentation/reminder_sheet.dart';
import '../domain/idea.dart';
import '../domain/ideas_filter.dart';
import 'idea_tile.dart';
import 'ideas_controller.dart';
import 'playback_controller.dart';
import 'rename_dialog.dart';

/// Onglet liste des idées : lecture, rappels, statuts.
/// La navigation (bottom bar persistante) vit dans le shell.
class IdeasPage extends StatefulWidget {
  const IdeasPage({
    super.key,
    required this.controller,
    required this.playback,
    required this.reminders,
    required this.audioDir,
    required this.highlightedIdeaId,
  });

  final IdeasController controller;
  final PlaybackController playback;
  final ReminderService reminders;
  final Directory audioDir;

  /// ID d'idée à mettre en avant (deep-link depuis une notification).
  final ValueNotifier<String?> highlightedIdeaId;

  @override
  State<IdeasPage> createState() => _IdeasPageState();
}

class _IdeasPageState extends State<IdeasPage> {
  final Map<String, GlobalKey> _tileKeys = <String, GlobalKey>{};
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
    widget.playback.addListener(_onChanged);
    widget.highlightedIdeaId.addListener(_onHighlight);
    widget.controller.refresh();
    // Ouverture depuis une notification : l'ID est déjà là.
    if (widget.highlightedIdeaId.value != null) _onHighlight();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    widget.playback.removeListener(_onChanged);
    widget.highlightedIdeaId.removeListener(_onHighlight);
    _scroll.dispose();
    super.dispose();
  }

  // Rebuild différé : plusieurs écrans peuvent écouter pendant une
  // transition d'onglet (AnimatedSwitcher), où un setState immédiat
  // pendant le build est interdit.
  void _onChanged() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
    // Sans ça, rien n'est redessiné tant que l'écran ne bouge pas : la
    // barre de lecture se figeait.
    WidgetsBinding.instance.scheduleFrame();
  }

  void _onHighlight() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _revealHighlight();
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  /// Affiche l'idée mise en avant : bon filtre, puis défilement jusqu'à elle.
  Future<void> _revealHighlight() async {
    setState(() {});
    final id = widget.highlightedIdeaId.value;
    if (id == null) return;
    // La liste charge peut-être encore (cold start).
    for (
      var attempt = 0;
      attempt < 3 && widget.controller.state != IdeasListState.loaded;
      attempt++
    ) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (!mounted) return;
    }
    final idea = widget.controller.ideas
        .where((idea) => idea.id == id)
        .firstOrNull;
    if (idea == null) {
      _snack(StringsScope.of(context).ideaNotFoundSnack);
      return;
    }
    widget.controller.filter = IdeasFilter.of(idea.status);
    if (!await _nextFrame()) return;
    // La liste ne construit que les tuiles proches de l'écran : on avance
    // par écrans jusqu'à celle qui est cherchée.
    if (_scroll.hasClients && _tileKeys[id]?.currentContext == null) {
      _scroll.jumpTo(0);
      if (!await _nextFrame()) return;
      while (_tileKeys[id]?.currentContext == null) {
        final position = _scroll.position;
        if (position.pixels >= position.maxScrollExtent) break;
        _scroll.jumpTo(
          (position.pixels + position.viewportDimension).clamp(
            0,
            position.maxScrollExtent,
          ),
        );
        if (!await _nextFrame()) return;
      }
    }
    final tile = _tileKeys[id]?.currentContext;
    if (tile == null || !tile.mounted) return;
    await Scrollable.ensureVisible(
      tile,
      alignment: 0.3,
      duration: const Duration(milliseconds: 300),
    );
  }

  /// Attend l'image suivante ; `false` si l'écran a disparu entre-temps.
  Future<bool> _nextFrame() async {
    // Les changements du contrôleur s'affichent avec une image de retard.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return false;
    await WidgetsBinding.instance.endOfFrame;
    return mounted;
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final strings = StringsScope.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings.appTitle)),
      body: switch (controller.state) {
        IdeasListState.initial || IdeasListState.loading => const Center(
          child: CircularProgressIndicator(),
        ),
        IdeasListState.error => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  controller.errorMessage ?? strings.captureError,
                  textAlign: TextAlign.center,
                  style: MurmurTextStyles.paragraph,
                ),
                const SizedBox(height: 16),
                MurmurButton(onPressed: controller.refresh, label: strings.retry),
              ],
            ),
          ),
        ),
        IdeasListState.loaded =>
          controller.ideas.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LucideIcons.audioLines,
                          size: 88,
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurface.withValues(alpha: 0.35),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          strings.ideasEmpty,
                          textAlign: TextAlign.center,
                          style: MurmurTextStyles.caption,
                        ),
                      ],
                    ),
                  ),
                )
              : _filteredList(controller),
      },
    );
  }

  Widget _filteredList(IdeasController controller) {
    final strings = StringsScope.of(context);
    final ideas = controller.visibleIdeas;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: MurmurSegments<IdeasFilter>(
            segments: [
              for (final filter in IdeasFilter.values)
                MurmurSegment(
                  value: filter,
                  label: strings.filterLabel(filter),
                ),
            ],
            selected: controller.filter,
            onChanged: _setFilter,
          ),
        ),
        Expanded(
          child: ideas.isEmpty
              ? Center(
                  child: Text(
                    strings.filterEmpty(controller.filter),
                    style: MurmurTextStyles.caption,
                  ),
                )
              : ListView.builder(
                  controller: _scroll,
                  itemCount: ideas.length,
                  itemBuilder: (context, index) {
                    final idea = ideas[index];
                    final key = _tileKeys.putIfAbsent(
                      idea.id,
                      () => GlobalKey(),
                    );
                    return IdeaTile(
                      key: key,
                      idea: idea,
                      highlighted: widget.highlightedIdeaId.value == idea.id,
                      playback: widget.playback,
                      audioDir: widget.audioDir,
                      onRename: _rename,
                      onStatus: _setStatus,
                      onDelete: _delete,
                      onRemind: _remind,
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _setFilter(IdeasFilter filter) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    widget.controller.filter = filter;
  }

  Future<void> _rename(Idea idea) =>
      showRenameDialog(context, idea: idea, controller: widget.controller);

  Future<void> _setStatus(Idea idea, IdeaStatus status) async {
    final strings = StringsScope.of(context);
    try {
      await widget.controller.setStatus(
        idea.id,
        status,
        reminders: widget.reminders,
      );
      final target = IdeasFilter.of(status);
      if (mounted && target != IdeasFilter.of(idea.status)) {
        _snack(strings.movedTo(strings.filterLabel(target)));
      }
    } catch (e) {
      if (!mounted) return;
      _snack('${strings.statusFailed} : $e');
    }
  }

  Future<void> _remind(Idea idea) async {
    await showModalBottomSheet<void>(
      context: context,
      // Hauteur libre : sinon « Annuler le rappel » sort de l'écran.
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ReminderSheet(
        idea: idea,
        controller: widget.controller,
        reminders: widget.reminders,
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _delete(Idea idea) async {
    final strings = StringsScope.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.deleteIdeaTitle),
        content: Text(
          strings.deleteIdeaBody,
          style: MurmurTextStyles.paragraph,
        ),
        actions: [
          MurmurButton(
            variant: MurmurButtonVariant.text,
            onPressed: () => Navigator.of(context).pop(true),
            label: strings.delete,
          ),
          // Le jaune va au choix sans risque.
          MurmurButton(
            onPressed: () => Navigator.of(context).pop(false),
            label: strings.keep,
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.playback.stopIfCurrent(idea.id);
      await widget.controller.deleteIdea(
        idea,
        widget.audioDir,
        reminders: widget.reminders,
      );
      widget.highlightedIdeaId.value = null;
    } catch (e) {
      if (!mounted) return;
      _snack('${strings.deleteFailed} : $e');
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
