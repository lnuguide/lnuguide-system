import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../utils/external_link.dart';

/// Opens an announcement link in the browser; shows an error if it cannot open.
class AnnouncementLinkButton extends StatelessWidget {
  const AnnouncementLinkButton({super.key, required this.url});

  final String url;

  Future<void> _open(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final uri = parseWebLink(url);
    var opened = false;
    if (uri != null) {
      try {
        opened = await openExternalLink(uri);
      } catch (_) {
        opened = false;
      }
    }
    if (!opened) {
      messenger.showSnackBar(
        const SnackBar(content: Text('This link could not be opened.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FilledButton.icon(
          onPressed: () => _open(context),
          icon: const Icon(Symbols.open_in_new_rounded, size: 18),
          label: const Text('Open link'),
        ),
        const SizedBox(height: 6),
        Text(
          url,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
