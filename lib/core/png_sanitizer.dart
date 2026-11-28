import 'dart:typed_data';

/// Algunos PNG del CDN oficial de Yostar llevan metadatos desproporcionados:
/// una imagen de 1650×900 puede ocupar decenas de MB, casi todo un único chunk
/// XMP `iTXt`. Entregar ese payload al códec de Flutter bloquea el isolate
/// principal (ANR) y en release infla el heap nativo.
///
/// [stripPngMetadata] recorre la cabecera de chunks (sin tocar píxeles) y
/// conserva sólo lo que afecta al renderizado: todos los críticos (bit 5 del
/// primer byte a 0: `IHDR`, `PLTE`, `IDAT`, `IEND`…) más los auxiliares
/// visuales (`tRNS`, `gAMA`, `sRGB`, `cHRM`, `iCCP`, `pHYs`, `bKGD`, `sBIT`) y
/// los de APNG (`acTL`, `fcTL`, `fdAT`). Descarta `iTXt`, `tEXt`, `zTXt`,
/// `eXIf`, `tIME`, `hIST`, `sPLT`…
///
/// Los chunks se copian **verbatim** (incluido su CRC), así que el resultado
/// sigue siendo un PNG válido sin recalcular nada. Cualquier anomalía
/// (firma incorrecta, chunk truncado, sin `IEND`) devuelve la entrada intacta:
/// preferimos no sanear a entregar algo corrupto.
Uint8List stripPngMetadata(Uint8List bytes) {
  if (!_isPng(bytes)) return bytes;

  final ByteData data = ByteData.sublistView(bytes);
  final BytesBuilder out = BytesBuilder(copy: false);
  out.add(Uint8List.sublistView(bytes, 0, 8));

  int offset = 8;
  bool reachedEnd = false;

  while (offset + 12 <= bytes.length) {
    final int length = data.getUint32(offset, Endian.big);
    // PNG limita length a 2^31-1; además el chunk debe caber en el buffer.
    if (length > 0x7FFFFFFF || offset + 12 + length > bytes.length) {
      return bytes;
    }
    final int chunkEnd = offset + 12 + length;

    final int type = (bytes[offset + 4] << 24) |
        (bytes[offset + 5] << 16) |
        (bytes[offset + 6] << 8) |
        bytes[offset + 7];
    final bool isCritical = (bytes[offset + 4] & 0x20) == 0;

    if (isCritical || _kKeepAncillary.contains(type)) {
      out.add(Uint8List.sublistView(bytes, offset, chunkEnd));
    }

    offset = chunkEnd;
    if (type == _kIend) {
      reachedEnd = true;
      break;
    }
  }

  return reachedEnd ? out.takeBytes() : bytes;
}

const int _kIend = 0x49454E44; // 'IEND'

/// Tipos `uint32` (big-endian) de los chunks auxiliares que sí se conservan.
const Set<int> _kKeepAncillary = {
  0x74524E53, // tRNS  transparencia
  0x67414D41, // gAMA  gamma
  0x73524742, // sRGB  espacio de color
  0x6348524D, // cHRM  cromaticidad
  0x69434350, // iCCP  perfil ICC
  0x70485973, // pHYs  densidad de píxeles
  0x624B4744, // bKGD  fondo sugerido
  0x73424954, // sBIT  bits significativos
  0x6163544C, // acTL  APNG: control de animación
  0x6663544C, // fcTL  APNG: control de frame
  0x66644154, // fdAT  APNG: datos de frame
};

bool _isPng(Uint8List b) {
  if (b.length < 8) return false;
  return b[0] == 0x89 &&
      b[1] == 0x50 &&
      b[2] == 0x4E &&
      b[3] == 0x47 &&
      b[4] == 0x0D &&
      b[5] == 0x0A &&
      b[6] == 0x1A &&
      b[7] == 0x0A;
}
