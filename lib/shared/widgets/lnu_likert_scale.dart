import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';

/// Seven-point agreement scale: Strongly Agree on the left, Strongly Disagree
/// on the right. Selection is reported as the option label so it matches the
/// string answers used by the assessment state.
class LnuLikertScale extends StatelessWidget {
  const LnuLikertScale({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final String? selected;
  final ValueChanged<String> onChanged;

  static const options = [
    'Strongly Agree',
    'Agree',
    'Slightly Agree',
    'Neutral',
    'Slightly Disagree',
    'Disagree',
    'Strongly Disagree',
  ];

  static const _sizes = <double>[44, 36, 30, 26, 30, 36, 44];
  static const _agree = Color(0xFF2E9E5B);
  static const _neutral = Color(0xFF8A94A3);
  static const _disagree = Color(0xFF7C4DBA);

  static Color colorFor(int index) =>
      index < 3 ? _agree : (index == 3 ? _neutral : _disagree);

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final selectedIndex = selected == null ? -1 : options.indexOf(selected!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FocusTraversalGroup(
          policy: ReadingOrderTraversalPolicy(),
          child: Shortcuts(
            shortcuts: const {
              SingleActivator(LogicalKeyboardKey.arrowLeft):
                  PreviousFocusIntent(),
              SingleActivator(LogicalKeyboardKey.arrowRight): NextFocusIntent(),
            },
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Shrink the circles uniformly if the row would not fit.
                final needed = 312.0;
                final factor = (constraints.maxWidth / needed).clamp(0.5, 1.0);
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var i = 0; i < options.length; i++)
                      _Choice(
                        label: options[i],
                        size: _sizes[i] * factor,
                        color: colorFor(i),
                        selected: i == selectedIndex,
                        onTap: () => onChanged(options[i]),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Text(
              'Agree',
              style: theme.textTheme.labelLarge?.copyWith(
                color: _agree,
                fontWeight: FontWeight.w700,
              ),
            ),
            Expanded(
              child: Text(
                selectedIndex < 0 ? 'Select one response' : selected!,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: palette.muted,
                ),
              ),
            ),
            Text(
              'Disagree',
              style: theme.textTheme.labelLarge?.copyWith(
                color: _disagree,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Choice extends StatefulWidget {
  const _Choice({
    required this.label,
    required this.size,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final double size;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_Choice> createState() => _ChoiceState();
}

class _ChoiceState extends State<_Choice> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final color = widget.color;
    final selected = widget.selected;
    final highlighted = _hovered || _focused;
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 160);

    return Tooltip(
      message: widget.label,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        selected: selected,
        inMutuallyExclusiveGroup: true,
        label: widget.label,
        excludeSemantics: true,
        child: FocusableActionDetector(
          mouseCursor: SystemMouseCursors.click,
          onShowHoverHighlight: (value) => setState(() => _hovered = value),
          onShowFocusHighlight: (value) => setState(() => _focused = value),
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                widget.onTap();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: SizedBox(
              width: widget.size + 8 < 40 ? 40 : widget.size + 8,
              height: 52,
              child: Center(
                child: AnimatedContainer(
                  duration: duration,
                  curve: Curves.easeOut,
                  width: widget.size + (highlighted && !selected ? 4 : 0),
                  height: widget.size + (highlighted && !selected ? 4 : 0),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected
                        ? color
                        : color.withValues(alpha: highlighted ? 0.16 : 0.06),
                    border: Border.all(
                      color: color,
                      width: selected || _focused ? 3 : 2,
                    ),
                    boxShadow: selected
                        ? [
                            BoxShadow(
                              color: color.withValues(alpha: 0.35),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ]
                        : null,
                  ),
                  child: selected
                      ? Icon(
                          Symbols.check_rounded,
                          color: Colors.white,
                          size: (widget.size * 0.6).clamp(14, 26),
                          weight: 700,
                        )
                      : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
