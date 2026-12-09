import 'package:url_launcher/url_launcher.dart';

/// Plan 133: the parsed URL when [raw] is a web link we may open, else null.
///
/// Only `https` (and `http` when [allowHttp]) with a host passes, so links
/// from server data can't open `intent:`, `file:`, `javascript:` or other
/// app schemes.
Uri? safeWebUri(String? raw, {bool allowHttp = false}) {
  final trimmed = raw?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null || uri.host.isEmpty) return null;
  final scheme = uri.scheme.toLowerCase();
  if (scheme == 'https' || (allowHttp && scheme == 'http')) return uri;
  return null;
}

/// Opens [raw] in the browser only when [safeWebUri] accepts it.
/// Returns false when the link was refused or could not be opened.
Future<bool> launchSafeHttpsUrl(
  String? raw, {
  bool allowHttp = false,
  LaunchMode mode = LaunchMode.externalApplication,
}) async {
  final uri = safeWebUri(raw, allowHttp: allowHttp);
  if (uri == null) return false;
  try {
    return await launchUrl(uri, mode: mode);
  } catch (_) {
    return false;
  }
}
