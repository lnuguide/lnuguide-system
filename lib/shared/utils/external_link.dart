import 'package:url_launcher/url_launcher.dart';

/// Returns an http/https [Uri] for [input], or null when it is not a safe web link.
/// A missing scheme is treated as https so "example.com/form" works.
Uri? parseWebLink(String input) {
  final text = input.trim();
  if (text.isEmpty || text.contains(RegExp(r'\s'))) return null;
  final hasScheme = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*:').hasMatch(text);
  final uri = Uri.tryParse(hasScheme ? text : 'https://$text');
  if (uri == null || !uri.hasAuthority || uri.host.isEmpty) return null;
  if (uri.scheme != 'http' && uri.scheme != 'https') return null;
  if (!uri.host.contains('.') && uri.host != 'localhost') return null;
  return uri;
}

/// Replaceable so tests do not open a real browser tab.
Future<bool> Function(Uri uri) openExternalLink = (uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);
