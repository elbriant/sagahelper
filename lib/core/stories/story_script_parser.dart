import 'package:sagahelper/core/stories/story_text_sanitizer.dart';
import 'package:sagahelper/models/stories/story_script.dart';

const int kMaxStoryCharacters = 2 * 1024 * 1024;

/// Convierte un `.txt` de AVG en líneas legibles.
///
/// Los comandos desconocidos se ignoran a propósito: el formato cambia entre
/// historias y un comando nuevo no puede impedir leer el resto.
StoryScript parseStoryScript(String raw) {
  if (raw.length > kMaxStoryCharacters) {
    throw const FormatException('Story is too large');
  }

  final List<StoryLine> lines = <StoryLine>[];
  List<String> sprites = <String>[];
  String? background;
  String? cg;
  int? focus;
  String? focusSlot;
  String? headerTitle;
  final Map<String, String> charSlots = <String, String>{};
  const List<String> slotOrder = <String>['l', 'm', 'r'];

  for (final String rawLine
      in raw.replaceFirst('\uFEFF', '').split(RegExp(r'\r?\n'))) {
    final String line = rawLine.trimRight();
    if (line.trim().isEmpty) continue;

    if (!line.startsWith('[')) {
      final String text = sanitizeStoryText(line);
      if (text.isEmpty) continue;
      lines.add(
        _line(
          speaker: null,
          text: text,
          sprites: sprites,
          background: background,
          cg: cg,
          focus: focus,
          isNarration: true,
          isSubtitle: false,
          choices: const <String>[],
        ),
      );
      continue;
    }

    final _ParsedCommand? command = _parseCommand(line);
    if (command == null) continue;

    switch (command.name) {
      case 'header':
        headerTitle = command.args.containsKey('title')
            ? sanitizeStoryText(command.args['title']!)
            : headerTitle;
      case 'dialog':
        break;
      case 'name':
        final String text = sanitizeStoryText(command.trailing);
        if (text.isEmpty) break;
        lines.add(
          _line(
            speaker: command.args['name'],
            text: text,
            sprites: sprites,
            background: background,
            cg: cg,
            focus: focus,
            isNarration: command.args['name'] == null,
            isSubtitle: false,
            choices: const <String>[],
          ),
        );
      case 'multiline':
        final String text = sanitizeStoryText(command.trailing);
        if (text.isEmpty) break;
        lines.add(
          _line(
            speaker: command.args['name'],
            text: text,
            sprites: sprites,
            background: background,
            cg: cg,
            focus: focus,
            isNarration: command.args['name'] == null,
            isSubtitle: false,
            choices: const <String>[],
          ),
        );
      case 'subtitle':
        final String text = sanitizeStoryText(command.args['text'] ?? '');
        if (text.isEmpty) break;
        lines.add(
          _line(
            speaker: null,
            text: text,
            sprites: sprites,
            background: background,
            cg: cg,
            focus: focus,
            isNarration: true,
            isSubtitle: true,
            choices: const <String>[],
          ),
        );
      case 'character':
        charSlots.clear();
        focusSlot = null;
        final List<String> next = <String>[
          if (command.args['name'] case final String name when name.isNotEmpty)
            name,
          if (command.args['name2'] case final String name when name.isNotEmpty)
            name,
        ];
        sprites = next.toSet().toList();
        focus = int.tryParse(command.args['focus'] ?? '');
      case 'charslot':
        final String name = command.args['name'] ?? '';
        if (name.isEmpty) {
          charSlots.clear();
          sprites = <String>[];
          focus = null;
          focusSlot = null;
          break;
        }
        final String slot = command.args['slot'] ?? 'm';
        charSlots[slot] = name;
        sprites = <String>[
          for (final String key in slotOrder)
            if (charSlots[key] case final String value when value.isNotEmpty)
              value,
        ];
        final String? nextFocus = command.args['focus'];
        if (nextFocus != null) {
          focusSlot = slotOrder.contains(nextFocus) ? nextFocus : null;
        } else {
          focusSlot = slot;
        }
        final int focusIndex =
            focusSlot == null ? -1 : slotOrder.indexOf(focusSlot);
        focus = focusIndex < 0 ? null : focusIndex + 1;
      case 'background':
        background = command.args['image'];
      case 'image':
        cg = command.args['image'];
      case 'decision':
        final String rawOptions = command.args['options'] ?? '';
        final List<String> choices = rawOptions
            .split(';')
            .map(sanitizeStoryText)
            .where((String value) => value.isNotEmpty)
            .toList();
        if (choices.isEmpty) break;
        lines.add(
          _line(
            speaker: null,
            text: '',
            sprites: sprites,
            background: background,
            cg: cg,
            focus: focus,
            isNarration: false,
            isSubtitle: false,
            choices: choices,
          ),
        );
      default:
        break;
    }
  }

  return StoryScript(
    lines: List<StoryLine>.unmodifiable(lines),
    headerTitle: headerTitle,
  );
}

StoryLine _line({
  required String? speaker,
  required String text,
  required List<String> sprites,
  required String? background,
  required String? cg,
  required int? focus,
  required bool isNarration,
  required bool isSubtitle,
  required List<String> choices,
}) {
  return StoryLine(
    speaker: speaker,
    text: text,
    spriteNames: List<String>.unmodifiable(sprites),
    background: background,
    cg: cg,
    focus: focus,
    isNarration: isNarration,
    isSubtitle: isSubtitle,
    choices: List<String>.unmodifiable(choices),
  );
}

class _ParsedCommand {
  const _ParsedCommand(this.name, this.args, this.trailing);

  final String name;
  final Map<String, String> args;
  final String trailing;
}

_ParsedCommand? _parseCommand(String line) {
  final int close = line.indexOf(']');
  if (close <= 1) return null;

  final String content = line.substring(1, close);
  final String trailing =
      close + 1 < line.length ? line.substring(close + 1) : '';

  final RegExpMatch? match =
      RegExp(r'^([A-Za-z][A-Za-z0-9_]*)(.*)$').firstMatch(content);
  if (match == null) return null;

  final String name = match.group(1)!.toLowerCase();
  final String rest = match.group(2)!;
  final Map<String, String> args = <String, String>{};

  if (name == 'name') {
    final String? value = _quotedAfterEquals(rest);
    if (value != null) args['name'] = value;
    return _ParsedCommand(name, args, trailing);
  }

  for (final RegExpMatch arg in _argumentPattern.allMatches(rest)) {
    final String? key = arg.group(1)?.toLowerCase();
    final String? value = arg.group(2) ?? arg.group(3);
    if (key != null && value != null) args[key] = value;
  }

  return _ParsedCommand(name, args, trailing);
}

final RegExp _argumentPattern = RegExp(
  r'([A-Za-z][A-Za-z0-9_]*)\s*=\s*(?:"([^"]*)"|([^,\s)]+))',
);

String? _quotedAfterEquals(String value) {
  final RegExpMatch? match =
      RegExp(r'^\s*=\s*(?:"([^"]*)"|([^,\s)]+))').firstMatch(value);
  return match?.group(1) ?? match?.group(2);
}
