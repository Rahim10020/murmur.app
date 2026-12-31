import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../features/capture/presentation/capture_controller.dart';
import '../features/capture/presentation/capture_sheet.dart';
import '../features/ideas/domain/idea.dart';
import '../features/ideas/domain/ideas_filter.dart';
import '../features/ideas/presentation/ideas_controller.dart';
import '../features/ideas/presentation/ideas_page.dart';
import '../features/ideas/presentation/playback_controller.dart';
import '../features/ideas/presentation/rename_dialog.dart';
import '../features/rediscovery/domain/rediscovery_policy.dart';
import '../features/rediscovery/presentation/rediscovery_session.dart';
import '../features/reminders/data/flutter_reminder_service.dart';
import '../features/settings/presentation/settings_page.dart';
import '../l10n/locale_controller.dart';
import '../l10n/strings_scope.dart';
import '../shared/widgets/murmur_nav_bar.dart';
import 'appearance.dart';
import 'motion.dart';

/// Coquille de navigation Murmur : bottom nav bar toujours visible.
///
/// Onglets ([MurmurNavTab], [IndexedStack], états conservés) : accueil,
/// découverte, paramètres. Le record est un bouton détaché à droite de la
/// pilule et ouvre la feuille de capture en modal par-dessus. Aucun bouton
/// retour dans les pages : on circule uniquement via la barre ; le retour
/// système revient à l'accueil.
class MurmurShell extends StatefulWidget {
  const MurmurShell({
    super.key,
    required this.controller,
    required this.capture,
    required this.playback,
    required this.reminders,
    required this.audioDir,
    required this.safetyDir,
    required this.appearance,
    required this.locale,
    required this.highlightedIdeaId,
    this.recordRequested,
  });

  final IdeasController controller;
  final CaptureController capture;
  final PlaybackController playback;
  final ReminderService reminders;
  final Directory audioDir;
  final Directory safetyDir;
  final AppearanceController appearance;
  final LocaleController locale;
  final ValueNotifier<String?> highlightedIdeaId;

  /// Passe à `true` quand un raccourci Android demande une capture ; la
  /// coquille ouvre la feuille et le remet à `false`.
  final ValueNotifier<bool>? recordRequested;

  @override
  State<MurmurShell> createState() => _MurmurShellState();
}

class _MurmurShellState extends State<MurmurShell>
    with SingleTickerProviderStateMixin {
  MurmurNavTab _tab = MurmurNavTab.home;
  bool _capturing = false;

  /// Fondu d'arrivée d'un onglet. Les trois onglets restent montés : chacun
  /// garde sa position de défilement.
  late final AnimationController _tabFade = AnimationController(
    vsync: this,
    duration: MurmurMotion.tabSwitch,
    value: 1,
  );
  late final Animation<double> _tabCurve = CurvedAnimation(
    parent: _tabFade,
    curve: MurmurMotion.curve,
  );

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
    widget.highlightedIdeaId.addListener(_onHighlight);
    widget.recordRequested?.addListener(_onRecordRequested);
    _onRecordRequested();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    widget.highlightedIdeaId.removeListener(_onHighlight);
    widget.recordRequested?.removeListener(_onRecordRequested);
    _tabFade.dispose();
    super.dispose();
  }

  // Le badge suit la DB : rebuild différé au prochain frame car les
  // notifications peuvent arriver pendant le build (refresh en initState).
  void _onChanged() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  void _onHighlight() {
    final id = widget.highlightedIdeaId.value;
    if (id != null && mounted) _showTab(MurmurNavTab.home);
  }

  void _showTab(MurmurNavTab tab) {
    if (tab == _tab) return;
    setState(() => _tab = tab);
    if (MediaQuery.disableAnimationsOf(context)) {
      _tabFade.value = 1;
    } else {
      _tabFade.forward(from: 0);
    }
  }

  void _onRecordRequested() {
    final requested = widget.recordRequested;
    if (requested == null || !requested.value) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !requested.value) return;
      requested.value = false;
      _openCaptureSheet();
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  Future<void> _openCaptureSheet() async {
    // Un raccourci peut arriver pendant une capture déjà ouverte.
    if (_capturing) return;
    _capturing = true;
    final Idea? saved;
    try {
      saved = await _showCaptureSheet();
    } finally {
      _capturing = false;
    }
    if (saved == null || !mounted) return;
    // La nouvelle idée est « à revoir » : elle doit être visible.
    widget.controller.filter = IdeasFilter.toReview;
    _offerTitle(saved);
  }

  /// Le titre se propose après la sauvegarde, sans rien bloquer.
  void _offerTitle(Idea idea) {
    final strings = StringsScope.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(strings.ideaKept),
          duration: const Duration(seconds: 6),
          persist: false,
          action: SnackBarAction(
            label: strings.giveTitle,
            onPressed: () {
              if (!mounted) return;
              showRenameDialog(
                context,
                idea: idea,
                controller: widget.controller,
              );
            },
          ),
        ),
      );
  }

  Future<Idea?> _showCaptureSheet() {
    return showModalBottomSheet<Idea>(
      context: context,
      isDismissible: true,
      enableDrag: false,
      builder: (_) => CaptureSheet(
        capture: widget.capture,
        onSaved: () => widget.controller.refresh(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final discoveryCount = RediscoveryPolicy.selectSession(
      widget.controller.ideas,
      DateTime.now().toUtc(),
    ).length;
    return PopScope(
      canPop: _tab == MurmurNavTab.home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && mounted) _showTab(MurmurNavTab.home);
      },
      child: Scaffold(
        body: FadeTransition(
          opacity: _tabCurve,
          child: ScaleTransition(
            scale: Tween<double>(
              begin: MurmurMotion.tabStartScale,
              end: 1,
            ).animate(_tabCurve),
            child: IndexedStack(
              index: _tab.index,
              children: [
                IdeasPage(
                  controller: widget.controller,
                  playback: widget.playback,
                  reminders: widget.reminders,
                  audioDir: widget.audioDir,
                  highlightedIdeaId: widget.highlightedIdeaId,
                ),
                RediscoverySessionPage(
                  controller: widget.controller,
                  playback: widget.playback,
                  audioDir: widget.audioDir,
                ),
                SettingsPage(
                  controller: widget.controller,
                  reminders: widget.reminders,
                  audioDir: widget.audioDir,
                  safetyDir: widget.safetyDir,
                  appearance: widget.appearance,
                  locale: widget.locale,
                  onRestored: () => widget.controller.refresh(),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              MurmurNavBarDefaults.horizontalMargin,
              0,
              MurmurNavBarDefaults.horizontalMargin,
              MurmurNavBarDefaults.bottomMargin,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Cède de la place au bouton record sur un écran étroit.
                Flexible(
                  child: MurmurNavBar(
                    selectedIndex: _tab.index,
                    onHome: () => _showTab(MurmurNavTab.home),
                    onDiscover: () => _showTab(MurmurNavTab.discovery),
                    onSettings: () => _showTab(MurmurNavTab.settings),
                    discoveryCount: discoveryCount,
                  ),
                ),
                const SizedBox(width: MurmurNavBarDefaults.recordGap),
                MurmurRecordButton(onTap: _openCaptureSheet),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
