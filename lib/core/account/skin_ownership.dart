import 'package:sagahelper/models/account/account_operator.dart';

/// Élite mínima de un skin por defecto: `#1` (base) y `#2` (E2). Devuelve
/// `null` para skins de pago/colaboración, que dependen del inventario.
int? defaultSkinElite(String skinId, String operatorId) {
  final String prefix = '$operatorId#';
  if (!skinId.startsWith(prefix)) return null;
  final String suffix = skinId.substring(prefix.length);
  if (suffix.contains('@')) return null;
  return switch (suffix) {
    '1' => 0,
    '2' => 2,
    _ => null,
  };
}

/// Un skin cuenta como poseído si es el arte base/E2 desbloqueado por élite o
/// si está en el inventario de skins de la cuenta.
bool accountOwnsSkin({
  required String skinId,
  required String operatorId,
  required AccountOperatorProgress progress,
  required Set<String> ownedSkins,
}) {
  int? elite = defaultSkinElite(skinId, operatorId);
  if (elite == null && !skinId.contains('@')) {
    final int separator = skinId.lastIndexOf('#');
    if (separator >= 0) {
      elite = switch (skinId.substring(separator + 1)) {
        '1' => 0,
        '2' => 2,
        _ => null,
      };
    }
  }
  if (elite != null) return elite <= progress.elite;
  return ownedSkins.contains(skinId) || progress.skin == skinId;
}
