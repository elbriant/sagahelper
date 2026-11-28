import 'package:flutter/material.dart';

import 'package:sagahelper/core/asset_service.dart';
import 'package:sagahelper/core/cached_image_provider.dart';
import 'package:sagahelper/core/global_data.dart';
import 'package:sagahelper/utils/extensions.dart';

/// `ImageProvider` del icono de subprofesión con resolución **local → remota**,
/// usando los mismos ids que el filtro de subprofesiones.
///
/// * **Local**: si `assets/subclasses/sub_<id>_icon.png` está en el manifiesto
///   (`AssetService.assetSet`, inicializado en `main` antes de `runApp`) se
///   devuelve el [AssetImage] ⇒ sin red.
/// * **Remoto**: si el asset no existe se descarga vía
///   [cachedImageProvider] (caché a disco en IO, HTTP del navegador en web).
///
/// El id se normaliza a minúsculas: los ids de `subProfDict` y los `FilterTag`
/// de la ruta de operadores van todos en minúsculas.
///
/// El dict **no gates** aquí: aunque el id no esté en `subProfDict` se devuelve
/// igualmente el provider (no romper); la validación del dict se hace para el
/// *nombre* vía [subProfessionDictName].
ImageProvider subProfessionIconProvider(String subProfessionId) {
  final String id = subProfessionId.toLowerCase();
  final String assetPath = 'assets/subclasses/sub_${id}_icon.png';

  if (AssetService.assetSet.contains(assetPath)) return AssetImage(assetPath);

  return cachedImageProvider(
    '$kSubProfessionIconRepo/sub_${id}_icon.png'.githubEncode(),
    filename: 'sub_${id}_icon.png',
  );
}

/// Nombre visible de la subprofesión tomado de `subProfDict`
/// (`cacheProvider.cachedModInfoTable["subProfDict"]`), la fuente de verdad de
/// ids — mismos ids que `subProfessionFilters()`, descartando `notchar*` /
/// `none*` igual que allí.
///
/// Devuelve `null` si el dict aún **no está cargado** o el id no está en él ⇒
/// el call site cae al fallback (`subProfessionTranslate` actual) sin romper.
String? subProfessionDictName(String subProfessionId, Object? subProfDict) {
  final String id = subProfessionId.toLowerCase();

  // Paridad con subProfessionFilters(): esas subprofesiones no se muestran.
  if (id.startsWith('notchar') || id.startsWith('none')) return null;
  if (subProfDict is! Map) return null;

  final Object? entry = subProfDict[id];
  if (entry is! Map) return null;

  final Object? name = entry['subProfessionName'];
  return name is String ? name : null;
}

/// Icono de subprofesión de **tamaño fijo**: pinta el resultado de
/// [subProfessionIconProvider] con `width`/`height` fijos y [BoxFit.contain].
///
/// Si ni el asset ni la red responden, el `errorBuilder` colapsa a un
/// [SizedBox.shrink]: se queda sin icono pero el chip o la tarjeta siguen
/// intactos.
class SubProfessionIcon extends StatelessWidget {
  const SubProfessionIcon({super.key, required this.id, this.size = 18});

  /// Id de subprofesión (p. ej. `watchman`); se normaliza a minúsculas.
  final String id;

  /// Tamaño fijo del icono (18×18 en el chip de cabecera).
  final double size;

  @override
  Widget build(BuildContext context) {
    return Image(
      image: subProfessionIconProvider(id),
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
    );
  }
}
