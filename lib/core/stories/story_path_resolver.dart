class StoryUnavailableException implements Exception {
  const StoryUnavailableException(this.storyTxt);

  final String storyTxt;

  @override
  String toString() => 'Story not available: $storyTxt';
}

/// Fallo transitorio al descargar el guion; el provider lo reintenta.
class StoryDownloadException implements Exception {
  const StoryDownloadException(this.storyTxt);

  final String storyTxt;

  @override
  String toString() => 'Story download failed: $storyTxt';
}

/// Candidatos de ruta para un `storyTxt`.
///
/// Los guiones antiguos guardan `_BEG`/`_END` en mayúsculas y algunos índices
/// traen el path con otra capitalización; se prueban las variantes baratas
/// antes de descargar.
List<String> storyFileCandidates(String storyTxt) {
  final String normalized = _normalize(storyTxt);
  if (normalized.isEmpty) return const <String>[];

  final String base = '/story/$normalized.txt';
  final List<String> result = <String>[base];
  final int slash = base.lastIndexOf('/');
  final String head = base.substring(0, slash + 1);
  final String file = base.substring(slash + 1);

  final String? suffixed = _uppercaseSuffix(file);
  if (suffixed != null) result.add('$head$suffixed');

  final String lower = base.toLowerCase();
  if (!result.contains(lower)) result.add(lower);

  return result.toSet().toList(growable: false);
}

String _normalize(String value) {
  String result = value.trim();
  while (result.startsWith('/')) {
    result = result.substring(1);
  }
  if (result.toLowerCase().endsWith('.txt')) {
    result = result.substring(0, result.length - 4);
  }
  if (result.startsWith('story/')) {
    result = result.substring('story/'.length);
  }
  return result;
}

String? _uppercaseSuffix(String file) {
  for (final String suffix in const <String>['beg', 'end']) {
    final String lowerSuffix = '_$suffix.txt';
    if (file.toLowerCase().endsWith(lowerSuffix)) {
      return '${file.substring(0, file.length - lowerSuffix.length)}_${suffix.toUpperCase()}.txt';
    }
  }
  return null;
}
