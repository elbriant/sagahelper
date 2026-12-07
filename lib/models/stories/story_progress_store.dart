import 'package:hive_ce/hive.dart';
import 'package:sagahelper/models/stories/story_progress.dart';

/// Progreso de lectura por servidor y fragmento. Es auxiliar: una caja
/// corrupta no puede impedir abrir el lector.
class StoryProgressStore {
  static const String boxName = 'story_progress';

  Box<dynamic>? _box;

  bool get isAvailable => _box != null;

  Future<void> init() async {
    try {
      _box = await Hive.openBox<dynamic>(boxName);
    } catch (_) {
      _box = null;
    }
  }

  StoryProgress? read(String serverKey, String partId) {
    final Box<dynamic>? box = _box;
    if (box == null) return null;
    try {
      return StoryProgress.fromJson(box.get(_key(serverKey, partId)));
    } catch (_) {
      return null;
    }
  }

  Future<void> save(
    String serverKey,
    String partId,
    StoryProgress progress,
  ) async {
    final Box<dynamic>? box = _box;
    if (box == null) return;
    try {
      await box.put(_key(serverKey, partId), progress.toJson());
    } catch (_) {
      // El progreso es auxiliar; un fallo de Hive no cierra el lector.
    }
  }

  Future<void> clear(String serverKey, String partId) async {
    final Box<dynamic>? box = _box;
    if (box == null) return;
    try {
      await box.delete(_key(serverKey, partId));
    } catch (_) {
      // Best-effort.
    }
  }

  Future<void> clearServer(String serverKey) async {
    final Box<dynamic>? box = _box;
    if (box == null) return;
    final String prefix = '$serverKey:';
    try {
      final List<dynamic> keys = box.keys
          .where((dynamic key) => key.toString().startsWith(prefix))
          .toList();
      for (final dynamic key in keys) {
        await box.delete(key);
      }
    } catch (_) {
      // Best-effort.
    }
  }

  String _key(String serverKey, String partId) => '$serverKey:$partId';
}
