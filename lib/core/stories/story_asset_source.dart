import 'package:sagahelper/core/global_data.dart';

/// La capa visual AVG está activa desde que sagapi-assets publicó `avg/*`.
/// `--dart-define=STORY_VISUALS=false` la apaga si hiciera falta.
const bool kStoryVisualAssetsEnabled = bool.fromEnvironment(
  'STORY_VISUALS',
  defaultValue: true,
);

/// Candidatos de nombre para un sprite AVG. El gamedata usa IDs como
/// `char_220_grani#5` o `avg_npc_009`; el asset elimina `#` y, en algunos
/// operadores, la variante intermedia `_1`.
List<String> storySpriteCandidates(String rawName) {
  if (!kStoryVisualAssetsEnabled) return const <String>[];
  final String name = rawName.trim();
  if (name.isEmpty) return const <String>[];

  final Set<String> files = <String>{};
  final int hash = name.indexOf('#');
  final int dollar = name.indexOf(r'$');
  final String suffix = dollar >= 0 ? name.substring(dollar) : '';
  final String withoutSuffix = dollar >= 0 ? name.substring(0, dollar) : name;

  if (hash > 0) {
    final String base = withoutSuffix.substring(0, hash);
    final String expression = withoutSuffix.substring(hash + 1);
    if (base.startsWith('avg_')) {
      // Los sprites AVG personalizados conservan `$1` y omiten `_1`.
      final String exprPart = expression == '1' ? '' : '_$expression';
      files.add('$base$exprPart$suffix.png');
      if (exprPart.isEmpty) files.add('${base}_1$suffix.png');
    } else {
      files.add('${base}_$expression.png');
      final RegExpMatch? variant = RegExp(r'^(.*)_\d+$').firstMatch(base);
      if (variant != null) {
        files.add('${variant.group(1)}_$expression.png');
      }
      files.add('$base.png');
    }
  } else {
    files.add('$name.png');
    files.add(
      '${name.replaceAll('#', '_').replaceAll('@', '_')}.png',
    );
  }
  files.add(
    '${withoutSuffix.replaceAll('#', '_').replaceAll('@', '_')}.png',
  );

  return files
      .where((String value) => value.isNotEmpty)
      .map(
        (String value) => '$kStoryCharacterRepo/${Uri.encodeComponent(value)}',
      )
      .toList();
}

List<String> storyBackgroundCandidates(String rawImage) {
  if (!kStoryVisualAssetsEnabled) return const <String>[];
  return _imageCandidates(kStoryBackgroundRepo, rawImage);
}

List<String> storyImageCandidates(String rawImage) {
  if (!kStoryVisualAssetsEnabled) return const <String>[];
  final String image = rawImage.trim().toLowerCase();
  final List<String> items = _imageCandidates(kStoryItemRepo, rawImage);
  final List<String> images = _imageCandidates(kStoryImageRepo, rawImage);
  // Los CGs de objetos (`cgitem_*`) viven en `avg/items`; el resto en
  // `avg/images`. Se prueban ambos porque el bundle histórico mezcló rutas.
  return image.startsWith('cgitem_') || image.startsWith('item_')
      ? <String>{...items, ...images}.toList()
      : <String>{...images, ...items}.toList();
}

bool isStoryPlaceholderImage(String name) {
  final String value = name.trim().toLowerCase();
  return value == 'bg_black' ||
      value == 'bg_white' ||
      value == 'bg_none' ||
      value == 'black' ||
      value == 'white' ||
      value.endsWith('_black') ||
      value.endsWith('_white');
}

List<String> _imageCandidates(String repo, String rawImage) {
  final String image = rawImage.trim();
  if (image.isEmpty) return const <String>[];
  final Set<String> names = <String>{
    image,
    if (image.startsWith(r'$')) image.substring(1),
  };
  return names
      .where((String value) => value.isNotEmpty)
      .map((String value) => '$repo/${Uri.encodeComponent('$value.png')}')
      .toList();
}
