import 'package:sagahelper/core/stories/story_asset_source.dart';
import 'package:sagahelper/core/stories/story_script_parser.dart';
import 'package:sagahelper/models/stories/story_cover.dart';

/// Extrae las imágenes de portada sin exigir que el guion tenga diálogo.
///
/// El lector necesita líneas de texto para ser útil, pero una tarjeta puede
/// usar un CG de un prólogo puramente visual. Por eso este parser no reutiliza
/// `StoryLine` ni descarta archivos vacíos de diálogo.
StoryCover parseStoryCover(String raw) {
  if (raw.length > kMaxStoryCharacters) {
    throw const FormatException('Story is too large');
  }

  final List<String> cgs = <String>[];
  final List<String> backgrounds = <String>[];
  final Set<String> seenCgs = <String>{};
  final Set<String> seenBackgrounds = <String>{};

  for (final String rawLine in raw.replaceFirst('\uFEFF', '').split('\n')) {
    final String line = rawLine.trim();
    if (!line.startsWith('[')) continue;

    final int close = line.indexOf(']');
    if (close <= 1) continue;
    final String content = line.substring(1, close);
    final RegExpMatch? command =
        RegExp(r'^([A-Za-z][A-Za-z0-9_]*)(.*)$').firstMatch(content);
    if (command == null) continue;

    final String name = command.group(1)!.toLowerCase();
    if (name != 'image' && name != 'background') continue;

    final RegExpMatch? arg = RegExp(
      r'image\s*=\s*(?:"([^"]*)"|([^,\s)]+))',
      caseSensitive: false,
    ).firstMatch(command.group(2)!);
    final String value = (arg?.group(1) ?? arg?.group(2) ?? '').trim();
    if (value.isEmpty || isStoryPlaceholderImage(value)) continue;

    if (name == 'image') {
      if (seenCgs.add(value)) cgs.add(value);
    } else if (seenBackgrounds.add(value)) {
      backgrounds.add(value);
    }
  }

  return StoryCover(
    cgs: List<String>.unmodifiable(cgs),
    backgrounds: List<String>.unmodifiable(backgrounds),
  );
}
