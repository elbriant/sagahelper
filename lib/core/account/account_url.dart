/// Servidor ArkPRTS por defecto. Se puede sobreescribir por build con
/// `--dart-define=ARKPRTS_BASE_URL=...` o desde Ajustes.
const String kArkprtsDefaultBaseUrl = String.fromEnvironment(
  'ARKPRTS_BASE_URL',
  defaultValue: 'https://arkprts.ashlen.top',
);

String normalizeAccountBaseUrl(String? raw) {
  final String value = (raw ?? '').trim();
  final Uri? uri = Uri.tryParse(value);
  if (value.isEmpty ||
      uri == null ||
      !uri.hasScheme ||
      (uri.scheme != 'http' && uri.scheme != 'https') ||
      uri.host.isEmpty) {
    return kArkprtsDefaultBaseUrl;
  }
  final String normalized = uri.toString();
  return normalized.endsWith('/')
      ? normalized.substring(0, normalized.length - 1)
      : normalized;
}
