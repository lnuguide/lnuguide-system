import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

class LnuHoverNavigation extends StatefulWidget {
  const LnuHoverNavigation({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final List<(String, IconData)> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  State<LnuHoverNavigation> createState() => _LnuHoverNavigationState();
}

class _LnuHoverNavigationState extends State<LnuHoverNavigation> {
  bool _isHovered = false;
  bool _isPinned = false;

  bool get _isExpanded => _isHovered || _isPinned;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        width: _isExpanded ? 256 : 80,
        color: Theme.of(context).colorScheme.surface,
        child: FocusTraversalGroup(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            children: [
              _buildPinToggle(context),
              for (var index = 0; index < widget.destinations.length; index++)
                _buildDestination(context, index),
            ],
          ),
        ),
      ),
    );
  }

  // Tap target for touch screens, where hover is not available.
  Widget _buildPinToggle(BuildContext context) {
    final label = _isPinned ? 'Collapse menu' : 'Expand menu';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Semantics(
        button: true,
        label: label,
        child: InkWell(
          onTap: () => setState(() => _isPinned = !_isPinned),
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 48,
            child: Row(
              children: [
                SizedBox(
                  width: 64,
                  child: Tooltip(
                    message: label,
                    child: Icon(
                      _isPinned ? Icons.menu_open : Icons.menu,
                      color: context.palette.muted,
                    ),
                  ),
                ),
                if (_isExpanded)
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(color: context.palette.muted),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDestination(BuildContext context, int index) {
    final (label, icon) = widget.destinations[index];
    final isSelected = widget.selectedIndex == index;

    final destination = Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Material(
          color: isSelected
              ? context.palette.primary.withValues(alpha: 0.1)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: () => widget.onDestinationSelected(index),
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              height: 48,
              child: Row(
                children: [
                  SizedBox(
                    width: 64,
                    child: Icon(
                      icon,
                      color: isSelected
                          ? context.palette.primary
                          : context.palette.muted,
                    ),
                  ),
                  if (_isExpanded)
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: isSelected
                              ? context.palette.primary
                              : context.palette.text,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return _isExpanded
        ? destination
        : Tooltip(message: label, child: destination);
  }
}
