import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/text_styles.dart';
import '../../../app/theme.dart';
import '../../../l10n/strings_scope.dart';
import '../../../shared/widgets/murmur_button.dart';
import '../domain/reminder_policy.dart';

/// Choix d'une date et d'une heure de rappel, dans le style de Murmur.
///
/// Remplace les sélecteurs Android, affichés en anglais et en jaune sur
/// clair. Retourne une heure locale, ou `null` si la feuille est fermée.
Future<DateTime?> showReminderDateSheet(
  BuildContext context, {
  required DateTime initial,
}) {
  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => ReminderDateSheet(initial: initial),
  );
}

class ReminderDateSheet extends StatefulWidget {
  const ReminderDateSheet({super.key, required this.initial, this.now});

  final DateTime initial;

  /// Instant courant, remplaçable en test.
  final DateTime Function()? now;

  /// Pas des minutes : les rappels ne sont pas livrés à la minute près.
  static const int minuteStep = 5;

  /// Horizon proposé.
  static const int maxDaysAhead = 365;

  @override
  State<ReminderDateSheet> createState() => _ReminderDateSheetState();
}

class _ReminderDateSheetState extends State<ReminderDateSheet> {
  late DateTime _day;
  late DateTime _month;
  late int _hour;
  late int _minute;

  DateTime get _now => (widget.now ?? DateTime.now)();

  DateTime get _today => DateUtils.dateOnly(_now);

  DateTime get _lastDay =>
      DateUtils.addDaysToDate(_today, ReminderDateSheet.maxDaysAhead);

  DateTime get _selection =>
      DateTime(_day.year, _day.month, _day.day, _hour, _minute);

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _day = DateUtils.dateOnly(initial);
    _month = DateTime(_day.year, _day.month);
    _hour = initial.hour;
    _minute = initial.minute - initial.minute % ReminderDateSheet.minuteStep;
  }

  bool get _isFuture =>
      _selection.isAfter(_now.add(ReminderPolicy.minimumLeadTime));

  @override
  Widget build(BuildContext context) {
    final strings = StringsScope.of(context);
    final canGoBack = _month.isAfter(DateTime(_today.year, _today.month));
    final canGoForward = _month.isBefore(
      DateTime(_lastDay.year, _lastDay.month),
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    strings.monthAndYear(_month.month, _month.year),
                    style: MurmurTextStyles.sectionTitle.copyWith(fontSize: 20),
                  ),
                ),
                IconButton(
                  tooltip: strings.previousMonth,
                  icon: const Icon(LucideIcons.chevronLeft),
                  onPressed: canGoBack ? () => _changeMonth(-1) : null,
                ),
                IconButton(
                  tooltip: strings.followingMonth,
                  icon: const Icon(LucideIcons.chevronRight),
                  onPressed: canGoForward ? () => _changeMonth(1) : null,
                ),
              ],
            ),
            const SizedBox(height: 8),
            _MonthGrid(
              month: _month,
              selected: _day,
              today: _today,
              firstDay: _today,
              lastDay: _lastDay,
              onSelected: (day) => setState(() => _day = day),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _TimeWheel(
                  key: const ValueKey('hour'),
                  label: strings.hour,
                  count: 24,
                  initial: _hour,
                  text: (index) => index.toString().padLeft(2, '0'),
                  onChanged: (index) => setState(() => _hour = index),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Text(':', style: MurmurTextStyles.sectionTitle),
                ),
                _TimeWheel(
                  key: const ValueKey('minute'),
                  label: strings.minute,
                  count: 60 ~/ ReminderDateSheet.minuteStep,
                  initial: _minute ~/ ReminderDateSheet.minuteStep,
                  text: (index) => (index * ReminderDateSheet.minuteStep)
                      .toString()
                      .padLeft(2, '0'),
                  onChanged: (index) => setState(
                    () => _minute = index * ReminderDateSheet.minuteStep,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            MurmurButton(
              onPressed: _isFuture ? _confirm : null,
              label: _isFuture
                  ? strings.remindAt(
                      strings.shortDateTime(
                        _day.day,
                        _day.month,
                        _hour,
                        _minute,
                      ),
                    )
                  : strings.timeAlreadyPast,
            ),
          ],
        ),
      ),
    );
  }

  void _changeMonth(int offset) {
    setState(() => _month = DateTime(_month.year, _month.month + offset));
  }

  void _confirm() => Navigator.of(context).pop(_selection);
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.selected,
    required this.today,
    required this.firstDay,
    required this.lastDay,
    required this.onSelected,
  });

  final DateTime month;
  final DateTime selected;
  final DateTime today;
  final DateTime firstDay;
  final DateTime lastDay;
  final ValueChanged<DateTime> onSelected;

  static const double _rowHeight = 40;

  @override
  Widget build(BuildContext context) {
    final strings = StringsScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    // Lundi d'abord en français, dimanche en anglais.
    final firstWeekday = strings.isFrench ? DateTime.monday : DateTime.sunday;
    final leading = (month.weekday - firstWeekday + 7) % 7;
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    // Toujours six semaines : la feuille ne saute pas d'un mois à l'autre.
    const weeks = 6;
    return Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: ExcludeSemantics(
                  child: Text(
                    strings.weekdayInitial((firstWeekday - 1 + i) % 7 + 1),
                    textAlign: TextAlign.center,
                    style: MurmurTextStyles.caption.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (var week = 0; week < weeks; week++)
          SizedBox(
            height: _rowHeight,
            child: Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: switch (week * 7 + i - leading + 1) {
                      final day when day >= 1 && day <= days => _dayCell(
                        context,
                        DateTime(month.year, month.month, day),
                      ),
                      _ => const SizedBox.shrink(),
                    },
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _dayCell(BuildContext context, DateTime day) {
    final strings = StringsScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final isSelected = day == selected;
    final enabled = !day.isBefore(firstDay) && !day.isAfter(lastDay);
    final foreground = isSelected ? scheme.surface : scheme.onSurface;
    return Semantics(
      button: true,
      selected: isSelected,
      enabled: enabled,
      label: '${day.day} ${strings.monthName(day.month)}',
      excludeSemantics: true,
      onTap: enabled ? () => onSelected(day) : null,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: enabled ? () => onSelected(day) : null,
          child: Center(
            child: Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? scheme.onSurface : null,
                border: day == today && !isSelected
                    ? Border.all(color: scheme.onSurface, width: 1.5)
                    : null,
              ),
              child: Text(
                '${day.day}',
                textScaler: MediaQuery.textScalerOf(
                  context,
                ).clamp(maxScaleFactor: 1.3),
                style: TextStyle(
                  fontFamily: MurmurTheme.fontFamily,
                  fontWeight: FontWeight.w500,
                  fontSize: 15,
                  color: foreground.withValues(alpha: enabled ? 1 : 0.3),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Roue de choix en boucle ; la valeur retenue est au centre, encadrée.
class _TimeWheel extends StatefulWidget {
  const _TimeWheel({
    super.key,
    required this.label,
    required this.count,
    required this.initial,
    required this.text,
    required this.onChanged,
  });

  final String label;
  final int count;
  final int initial;
  final String Function(int index) text;
  final ValueChanged<int> onChanged;

  @override
  State<_TimeWheel> createState() => _TimeWheelState();
}

class _TimeWheelState extends State<_TimeWheel> {
  static const double _itemHeight = 44;

  late final FixedExtentScrollController _scroll = FixedExtentScrollController(
    initialItem: widget.initial,
  );
  late int _index = widget.initial;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: widget.label,
      value: widget.text(_index),
      increasedValue: widget.text((_index + 1) % widget.count),
      decreasedValue: widget.text((_index - 1) % widget.count),
      onIncrease: () => _step(1),
      onDecrease: () => _step(-1),
      excludeSemantics: true,
      child: SizedBox(
        width: 84,
        height: _itemHeight * 3,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              height: _itemHeight,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: scheme.onSurface, width: 1.5),
              ),
            ),
            ListWheelScrollView.useDelegate(
              controller: _scroll,
              itemExtent: _itemHeight,
              diameterRatio: 100,
              overAndUnderCenterOpacity: 0.35,
              physics: const FixedExtentScrollPhysics(),
              onSelectedItemChanged: (item) {
                setState(() => _index = item % widget.count);
                widget.onChanged(_index);
              },
              childDelegate: ListWheelChildLoopingListDelegate(
                children: [
                  for (var i = 0; i < widget.count; i++)
                    Center(
                      child: Text(
                        widget.text(i),
                        textScaler: MediaQuery.textScalerOf(
                          context,
                        ).clamp(maxScaleFactor: 1.3),
                        style: MurmurTextStyles.sectionTitle,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _step(int offset) => _scroll.jumpToItem(_scroll.selectedItem + offset);
}
