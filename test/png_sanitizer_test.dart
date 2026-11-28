import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/core/png_sanitizer.dart';

/// Construye un chunk PNG con CRC dummy (el sanitizer copia verbatim, no valida
/// CRC; para el test basta con la estructura length/type/data/CRC).
Uint8List _chunk(String type, List<int> data) {
  final ByteData header = ByteData(8);
  header.setUint32(0, data.length, Endian.big);
  for (int i = 0; i < 4; i++) {
    header.setUint8(4 + i, type.codeUnitAt(i));
  }
  return Uint8List.fromList([
    ...header.buffer.asUint8List(),
    ...data,
    0, 0, 0, 0, // CRC dummy
  ]);
}

const List<int> _signature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

Uint8List _png(List<List<int>> chunks) =>
    Uint8List.fromList([..._signature, for (final c in chunks) ...c]);

/// Lista los tipos de chunk presentes en un PNG (recorrido independiente).
List<String> _types(Uint8List png) {
  final List<String> out = [];
  final ByteData data = ByteData.sublistView(png);
  int offset = 8;
  while (offset + 12 <= png.length) {
    final int length = data.getUint32(offset, Endian.big);
    out.add(String.fromCharCodes(png, offset + 4, offset + 8));
    offset += 12 + length;
  }
  return out;
}

void main() {
  final Uint8List ihdr = _chunk('IHDR', List<int>.filled(13, 1));
  final Uint8List idat = _chunk('IDAT', List<int>.filled(16, 2));
  final Uint8List iend = _chunk('IEND', const []);

  test('no toca datos que no son PNG', () {
    final Uint8List jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]);
    expect(identical(stripPngMetadata(jpeg), jpeg), isTrue);
  });

  test('devuelve intacto un PNG truncado (sin IEND)', () {
    final Uint8List truncated =
        Uint8List.fromList([..._signature, ...ihdr, ...idat]);
    expect(identical(stripPngMetadata(truncated), truncated), isTrue);
  });

  test('elimina iTXt/tEXt/zTXt/eXIf/tIME y conserva críticos', () {
    final Uint8List png = _png([
      ihdr,
      _chunk('tEXt', List<int>.filled(40, 65)),
      _chunk('iTXt', List<int>.filled(4000, 66)),
      _chunk('zTXt', List<int>.filled(30, 67)),
      _chunk('eXIf', List<int>.filled(20, 68)),
      _chunk('tIME', List<int>.filled(7, 69)),
      idat,
      iend,
    ]);

    final Uint8List clean = stripPngMetadata(png);

    expect(_types(clean), ['IHDR', 'IDAT', 'IEND']);
    expect(clean.length, lessThan(png.length));
    // Sigue siendo un PNG con firma válida.
    expect(clean.sublist(0, 8), _signature);
  });

  test('conserva auxiliares visuales (tRNS/iCCP/gAMA/sRGB) y pHYs', () {
    final Uint8List png = _png([
      ihdr,
      _chunk('gAMA', List<int>.filled(4, 1)),
      _chunk('sRGB', List<int>.filled(1, 0)),
      _chunk('iCCP', List<int>.filled(120, 2)),
      _chunk('tRNS', List<int>.filled(6, 3)),
      _chunk('pHYs', List<int>.filled(9, 4)),
      _chunk('iTXt', List<int>.filled(500, 5)),
      idat,
      iend,
    ]);

    expect(_types(stripPngMetadata(png)), [
      'IHDR',
      'gAMA',
      'sRGB',
      'iCCP',
      'tRNS',
      'pHYs',
      'IDAT',
      'IEND',
    ]);
  });

  test('conserva los chunks de APNG (acTL/fcTL/fdAT)', () {
    final Uint8List png = _png([
      ihdr,
      _chunk('acTL', List<int>.filled(8, 1)),
      _chunk('fcTL', List<int>.filled(26, 2)),
      _chunk('IDAT', List<int>.filled(8, 3)),
      _chunk('fdAT', List<int>.filled(12, 4)),
      iend,
    ]);

    expect(_types(stripPngMetadata(png)), ['IHDR', 'acTL', 'fcTL', 'IDAT', 'fdAT', 'IEND']);
  });

  test('el contenido de los chunks conservados es idéntico (CRC incluido)', () {
    final Uint8List png = _png([
      ihdr,
      _chunk('iTXt', List<int>.filled(100, 6)),
      idat,
      iend,
    ]);

    final Uint8List clean = stripPngMetadata(png);
    final Uint8List expected = _png([ihdr, idat, iend]);
    expect(clean, expected);
  });
}
