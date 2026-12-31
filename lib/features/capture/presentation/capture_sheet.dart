import 'package:material_ui/material_ui.dart';
import 'package:lucide_flutter/lucide_flutter.dart';

import '../../../app/text_styles.dart';
import '../../../l10n/strings_scope.dart';
import '../../../shared/widgets/murmur_button.dart';
import '../../ideas/presentation/idea_display.dart';
import 'capture_controller.dart';

/// Panneau de capture : un seul geste pour démarrer, un seul pour garder.
/// Se ferme avec l'idée gardée, ou `null` si la capture est abandonnée.
class CaptureSheet extends StatefulWidget {
  const CaptureSheet({super.key, required this.capture, required this.onSaved});

  final CaptureController capture;
  final Future<void> Function() onSaved;

  @override
  State<CaptureSheet> createState() => _CaptureSheetState();
}

class _CaptureSheetState extends State<CaptureSheet> {
  @override
  void initState() {
    super.initState();
    widget.capture.addListener(_onChanged);
    widget.capture.start();
  }

  @override
  void dispose() {
    widget.capture.removeListener(_onChanged);
    super.dispose();
  }

  // Rebuild différé : voir IdeasPage._onChanged (transitions d'onglet).
  void _onChanged() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  Widget build(BuildContext context) {
    final capture = widget.capture;
    return PopScope(
      // Pendant la sauvegarde aussi : un échec doit rester visible.
      canPop:
          capture.state != CaptureState.recording &&
          capture.state != CaptureState.saving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || capture.state != CaptureState.recording) return;
        final abandon = await _confirmAbandon();
        if (abandon == true && context.mounted) {
          await capture.discard();
          if (context.mounted) Navigator.of(context).pop();
        }
      },
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                formatDuration(capture.elapsed),
                style: Theme.of(context).textTheme.displaySmall,
              ),
              const SizedBox(height: 8),
              Text(_headline(capture), style: MurmurTextStyles.paragraph),
              if (capture.errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  capture.errorMessage!,
                  textAlign: TextAlign.center,
                  style: MurmurTextStyles.paragraph,
                ),
              ],
              const SizedBox(height: 24),
              _actions(context, capture),
            ],
          ),
        ),
      ),
    );
  }

  String _headline(CaptureController capture) {
    final strings = StringsScope.of(context);
    return switch (capture.state) {
      CaptureState.recording when capture.isPaused => strings.capturePaused,
      CaptureState.recording => strings.captureRecording,
      CaptureState.saving => strings.captureSaving,
      CaptureState.permissionDenied => strings.captureMicDenied,
      CaptureState.error => strings.captureError,
      CaptureState.idle => strings.captureIdle,
    };
  }

  Widget _actions(BuildContext context, CaptureController capture) {
    final strings = StringsScope.of(context);
    switch (capture.state) {
      case CaptureState.recording:
        // L'un sous l'autre : côte à côte, les libellés sont coupés sur un
        // écran de 360 px.
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MurmurButton(
              onPressed: () async {
                await capture.stopAndSave();
                // Échec : la feuille reste ouverte avec l'explication.
                if (capture.state != CaptureState.idle) return;
                await widget.onSaved();
                if (context.mounted) {
                  Navigator.of(context).pop(capture.lastSaved);
                }
              },
              icon: LucideIcons.square,
              label: strings.stopAndKeep,
            ),
            const SizedBox(height: 8),
            MurmurButton(
              variant: MurmurButtonVariant.secondary,
              onPressed: () async {
                final abandon = await _confirmAbandon();
                if (abandon != true) return;
                await capture.discard();
                if (context.mounted) Navigator.of(context).pop();
              },
              icon: LucideIcons.x,
              label: strings.abandon,
            ),
          ],
        );
      case CaptureState.saving:
        return const CircularProgressIndicator();
      case CaptureState.permissionDenied:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              strings.micSettingsHint,
              textAlign: TextAlign.center,
              style: MurmurTextStyles.paragraph,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: MurmurButton(
                    onPressed: () => capture.start(),
                    icon: LucideIcons.mic,
                    label: strings.retry,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: MurmurButton(
                    variant: MurmurButtonVariant.secondary,
                    onPressed: () {
                      capture.reset();
                      Navigator.of(context).pop();
                    },
                    label: strings.close,
                  ),
                ),
              ],
            ),
          ],
        );
      case CaptureState.error:
      case CaptureState.idle:
        return MurmurButton(
          onPressed: () {
            capture.reset();
            Navigator.of(context).pop();
          },
          label: strings.close,
        );
    }
  }

  Future<bool?> _confirmAbandon() {
    final strings = StringsScope.of(context);
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.abandonRecordTitle),
        content: Text(
          strings.abandonRecordBody,
          style: MurmurTextStyles.paragraph,
        ),
        actions: [
          MurmurButton(
            variant: MurmurButtonVariant.text,
            onPressed: () => Navigator.of(context).pop(true),
            label: strings.abandon,
          ),
          // Le jaune va au choix sans risque.
          MurmurButton(
            onPressed: () => Navigator.of(context).pop(false),
            label: strings.onboardContinue,
          ),
        ],
      ),
    );
  }
}
