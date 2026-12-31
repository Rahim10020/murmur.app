import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:lucide_flutter/lucide_flutter.dart';

import '../../../l10n/app_strings.dart';
import '../../../l10n/strings_scope.dart';
import '../../../shared/widgets/murmur_menu.dart';
import '../domain/idea.dart';
import '../domain/ideas_filter.dart';
import 'idea_display.dart';
import 'playback_controller.dart';

/// Tuile d'une idée : lecture, menu d'actions (rappel compris), surlignage
/// deep-link.
class IdeaTile extends StatelessWidget {
  const IdeaTile({
    super.key,
    required this.idea,
    required this.highlighted,
    required this.playback,
    required this.audioDir,
    required this.onRename,
    required this.onStatus,
    required this.onDelete,
    required this.onRemind,
  });

  final Idea idea;
  final bool highlighted;
  final PlaybackController playback;
  final Directory audioDir;
  final Future<void> Function(Idea idea) onRename;
  final Future<void> Function(Idea idea, IdeaStatus status) onStatus;
  final Future<void> Function(Idea idea) onDelete;
  final Future<void> Function(Idea idea) onRemind;

  @override
  Widget build(BuildContext context) {
    final strings = StringsScope.of(context);
    final playing = playback.isPlaying(idea.id);
    final loading =
        playback.state == PlaybackState.loading &&
        playback.currentIdeaId == idea.id;
    final audioPath = '${audioDir.path}/${idea.audioFileName}';
    final hasReminder = idea.reminderAtUtc != null;
    final tile = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: loading
              ? const SizedBox(
                  width: 48,
                  height: 48,
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              : IconButton(
                  tooltip: playing ? strings.pause : strings.play,
                  icon: Icon(playing ? LucideIcons.pause : LucideIcons.play),
                  onPressed: () => playback.toggle(idea, audioPath),
                ),
          title: Text(
            fallbackTitle(idea, strings),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(_subtitle(hasReminder, strings)),
          trailing: Builder(
            builder: (rowContext) => IconButton(
              tooltip: strings.actions,
              icon: const Icon(LucideIcons.ellipsis),
              onPressed: () => showMurmurMenu(
                anchorContext: rowContext,
                items: _menuItems(hasReminder, strings),
              ),
            ),
          ),
        ),
        if (playback.isActiveFor(idea.id))
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _ProgressBar(
              position: playback.position,
              total:
                  playback.totalDuration ??
                  Duration(milliseconds: idea.durationMs),
              onSeek: playback.seekTo,
            ),
          ),
      ],
    );
    if (!highlighted) return tile;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: scheme.primary.withValues(alpha: 0.15),
      child: tile,
    );
  }

  /// Le statut actuel n'est pas proposé : ce serait une action sans effet.
  List<MurmurMenuItem> _menuItems(bool hasReminder, AppStrings strings) => [
    MurmurMenuItem(
      icon: hasReminder ? LucideIcons.bellRing : LucideIcons.bell,
      label: hasReminder ? strings.editReminder : strings.addReminder,
      onTap: () => onRemind(idea),
    ),
    MurmurMenuItem(
      icon: LucideIcons.pencil,
      label: strings.rename,
      onTap: () => onRename(idea),
    ),
    for (final (status, icon, label) in [
      (IdeaStatus.inProgress, LucideIcons.hourglass, strings.markInProgress),
      (IdeaStatus.done, LucideIcons.check, strings.markDone),
      (IdeaStatus.archived, LucideIcons.archive, strings.archive),
      (IdeaStatus.toReview, LucideIcons.rotateCcw, strings.backToReview),
    ])
      if (status != idea.status)
        MurmurMenuItem(
          icon: icon,
          label: label,
          onTap: () => onStatus(idea, status),
        ),
    MurmurMenuItem(
      icon: LucideIcons.trash,
      label: strings.delete,
      onTap: () => onDelete(idea),
    ),
  ];

  String _subtitle(bool hasReminder, AppStrings strings) {
    final buffer = StringBuffer(
      formatDuration(Duration(milliseconds: idea.durationMs)),
    );
    // Le filtre dit déjà « À revoir » ou « En cours » ; seules les idées
    // rangées mélangent deux statuts.
    if (IdeasFilter.of(idea.status) == IdeasFilter.putAway) {
      buffer.write(' \u2022 ${statusLabelFor(idea.status, strings)}');
    }
    if (hasReminder) {
      buffer.write(' \u2022 ${formatReminder(idea.reminderAtUtc!, strings)}');
    }
    if (playback.state == PlaybackState.error &&
        playback.currentIdeaId == idea.id) {
      buffer.write(' \u2022 ${strings.playbackError}');
    }
    return buffer.toString();
  }
}

class _ProgressBar extends StatefulWidget {
  const _ProgressBar({
    required this.position,
    required this.total,
    required this.onSeek,
  });

  final Duration position;
  final Duration total;
  final Future<void> Function(Duration target) onSeek;

  @override
  State<_ProgressBar> createState() => _ProgressBarState();
}

class _ProgressBarState extends State<_ProgressBar> {
  /// Position sous le doigt pendant un glissé, `null` sinon.
  double? _dragMs;

  @override
  Widget build(BuildContext context) {
    final maxMs = widget.total.inMilliseconds;
    final valueMs =
        _dragMs ?? widget.position.inMilliseconds.clamp(0, maxMs).toDouble();
    return Row(
      children: [
        Text(formatDuration(Duration(milliseconds: valueMs.toInt()))),
        Expanded(
          child: Slider(
            value: maxMs == 0 ? 0 : valueMs.clamp(0, maxMs).toDouble(),
            max: maxMs == 0 ? 1 : maxMs.toDouble(),
            onChanged: maxMs == 0
                ? null
                : (value) => setState(() => _dragMs = value),
            // Seek au relâcher : évite une rafale de seeks pendant le drag.
            onChangeEnd: (value) async {
              await widget.onSeek(Duration(milliseconds: value.toInt()));
              if (mounted) setState(() => _dragMs = null);
            },
          ),
        ),
        Text(formatDuration(widget.total)),
      ],
    );
  }
}
