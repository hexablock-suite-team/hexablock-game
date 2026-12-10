/// Compile-time backend base URL supplied via `--dart-define=API_BASE_URL=...`
/// (`ADR-0012`). Empty by default so offline/guest play works out of the box.
const String apiBaseUrl = String.fromEnvironment('API_BASE_URL');

/// Parses [raw] into a normalized `http` / `https` base [Uri] without a
/// trailing slash, or returns `null` when empty or invalid.
Uri? parseApiBaseUrl(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return null;
  }
  final parsed = Uri.tryParse(trimmed);
  if (parsed == null || !parsed.hasScheme || parsed.host.isEmpty) {
    return null;
  }
  if (parsed.scheme != 'http' && parsed.scheme != 'https') {
    return null;
  }
  final normalizedPath = parsed.path.endsWith('/')
      ? parsed.path.substring(0, parsed.path.length - 1)
      : parsed.path;
  return parsed.replace(path: normalizedPath);
}
