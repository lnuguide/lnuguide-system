import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../demo/messaging_demo_data.dart';

/// Index of the newest message written by the current user, or -1.
/// The receipt is shown only there, so it is not repeated under every bubble.
int latestOutgoingIndex(List<DemoChatMessage> messages) =>
    messages.lastIndexWhere((message) => message.isOutgoing);

/// Compact Sent / Seen marker for the latest outgoing message.
///
/// "Delivered" is intentionally not shown: nothing can confirm delivery
/// without a backend. "Seen" only appears when the message carries a seen
/// time, which in this demo comes from sample data.
class LnuReadReceipt extends StatelessWidget {
  const LnuReadReceipt({super.key, required this.message});

  final DemoChatMessage message;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final seen = message.seenAt != null;
    final label = seen ? 'Seen ${message.seenAt}' : 'Sent';
    final color = seen ? palette.primary : palette.muted;

    return Tooltip(
      message: seen
          ? 'Sample read status. Real read receipts need backend support.'
          : 'Added to this preview. Delivery and read status are not tracked.',
      child: Semantics(
        label: seen ? 'Seen at ${message.seenAt}' : 'Sent, not yet seen',
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              seen ? Symbols.done_all_rounded : Symbols.check_rounded,
              size: 14,
              color: color,
            ),
            const SizedBox(width: 3),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: color,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
