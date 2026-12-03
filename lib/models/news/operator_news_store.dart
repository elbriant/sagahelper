import 'package:hive_ce/hive.dart';
import 'package:sagahelper/models/news/operator_news_record.dart';

/// Guarda los registros de operadores conocidos, uno por servidor.
///
/// Box propia (no `config`): no es configuración, es estado del gamedata.
class OperatorNewsStore {
  static const String boxName = 'operator_news';

  Box<dynamic>? _box;

  bool get isAvailable => _box != null;

  Future<void> init() async {
    try {
      _box = await Hive.openBox<dynamic>(boxName);
    } catch (_) {
      // El historial de NEW es auxiliar: una caja corrupta no debe impedir
      // arrancar.
      _box = null;
    }
  }

  OperatorNewsRecord? read(String serverKey) {
    final Box<dynamic>? box = _box;
    if (box == null) return null;
    return OperatorNewsRecord.fromJson(box.get(serverKey));
  }

  Future<void> write(String serverKey, OperatorNewsRecord record) async {
    final Box<dynamic>? box = _box;
    if (box == null) return;
    await box.put(serverKey, record.toJson());
  }

  Future<void> remove(String serverKey) async {
    final Box<dynamic>? box = _box;
    if (box == null) return;
    await box.delete(serverKey);
  }
}
