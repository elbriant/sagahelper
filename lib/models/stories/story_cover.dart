import 'package:flutter/foundation.dart';

@immutable
class StoryCover {
  const StoryCover({
    required this.cgs,
    required this.backgrounds,
  });

  final List<String> cgs;
  final List<String> backgrounds;

  bool get isEmpty => cgs.isEmpty && backgrounds.isEmpty;

  static const StoryCover empty = StoryCover(
    cgs: <String>[],
    backgrounds: <String>[],
  );
}
