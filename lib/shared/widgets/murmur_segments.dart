import 'package:material_ui/material_ui.dart';

import '../../app/motion.dart';
import '../../app/theme.dart';

/// Choix proposé par [MurmurSegments].
class MurmurSegment<T> {
  const MurmurSegment({required this.value, required this.label, this.icon});

  final T value;
  final String label;
  final IconData? icon;
}

/// Valeurs par défaut centralisées du sélecteur.
class MurmurSegmentsDefaults {
  const MurmurSegmentsDefaults._();

  static const double height = 48;
  static const double borderRadius = 16;
  static const double outlineWidth = 1.5;
  static const double inset = 4;
  static const double fontSize = 14;
  static const double iconSize = 16;
}

/// Sélecteur à choix unique : contour des boutons, choix actif en plein
/// comme l'onglet actif de la barre (encre en clair, blanc en sombre).
///
/// Remplace le `SegmentedButton` Material, qui coupait « Système » et
/// « Sombre » sur deux lignes. Un libellé trop long rétrécit.
class MurmurSegments<T> extends StatelessWidget {
  const MurmurSegments({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
  });

  final List<MurmurSegment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: MurmurSegmentsDefaults.height,
      padding: const EdgeInsets.all(MurmurSegmentsDefaults.inset),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(
          MurmurSegmentsDefaults.borderRadius,
        ),
        border: Border.all(
          color: scheme.onSurface,
          width: MurmurSegmentsDefaults.outlineWidth,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final segment in segments)
            Expanded(
              child: _Segment(
                segment: segment,
                selected: segment.value == selected,
                onTap: () => onChanged(segment.value),
              ),
            ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.segment,
    required this.selected,
    required this.onTap,
  });

  final MurmurSegment<Object?> segment;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground = selected ? scheme.surface : scheme.onSurface;
    final radius = BorderRadius.circular(
      MurmurSegmentsDefaults.borderRadius - MurmurSegmentsDefaults.inset,
    );
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: AnimatedContainer(
        duration: MurmurMotion.scaled(context, MurmurMotion.selection),
        curve: MurmurMotion.curve,
        decoration: BoxDecoration(
          borderRadius: radius,
          color: scheme.onSurface.withValues(alpha: selected ? 1 : 0),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (segment.icon != null) ...[
                        Icon(
                          segment.icon,
                          size: MurmurSegmentsDefaults.iconSize,
                          color: foreground,
                        ),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        segment.label,
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: MurmurTheme.fontFamily,
                          fontWeight: FontWeight.w500,
                          fontSize: MurmurSegmentsDefaults.fontSize,
                          color: foreground,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
