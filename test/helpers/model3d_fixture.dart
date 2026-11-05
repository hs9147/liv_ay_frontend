import 'dart:convert';
import 'dart:typed_data';

/// 외부 API 없이 재현하는 내장 BIN GLB2: 양면 재질의 파란 직육면체.
Uint8List model3dFixture() {
  final positions = [
    -.4,
    -1.0,
    -.25,
    .4,
    -1.0,
    -.25,
    .4,
    1.0,
    -.25,
    -.4,
    1.0,
    -.25,
    -.4,
    -1.0,
    .25,
    .4,
    -1.0,
    .25,
    .4,
    1.0,
    .25,
    -.4,
    1.0,
    .25,
  ];
  final indices = [
    0,
    2,
    1,
    0,
    3,
    2,
    4,
    5,
    6,
    4,
    6,
    7,
    0,
    1,
    5,
    0,
    5,
    4,
    3,
    7,
    6,
    3,
    6,
    2,
    0,
    4,
    7,
    0,
    7,
    3,
    1,
    2,
    6,
    1,
    6,
    5,
  ];
  final bin = ByteData(positions.length * 4 + indices.length * 2);
  for (var i = 0; i < positions.length; i++) {
    bin.setFloat32(i * 4, positions[i], Endian.little);
  }
  for (var i = 0; i < indices.length; i++) {
    bin.setUint16(positions.length * 4 + i * 2, indices[i], Endian.little);
  }
  final doc = {
    'asset': {'version': '2.0'},
    'scene': 0,
    'scenes': [
      {
        'nodes': [0],
      },
    ],
    'nodes': [
      {'mesh': 0},
    ],
    'meshes': [
      {
        'primitives': [
          {
            'attributes': {'POSITION': 0},
            'indices': 1,
            'material': 0,
          },
        ],
      },
    ],
    'materials': [
      {
        'doubleSided': true,
        'pbrMetallicRoughness': {
          'baseColorFactor': [.15, .4, .8, 1.0],
          'metallicFactor': 0,
          'roughnessFactor': 1,
        },
      },
    ],
    'buffers': [
      {'byteLength': bin.lengthInBytes},
    ],
    'bufferViews': [
      {'buffer': 0, 'byteOffset': 0, 'byteLength': positions.length * 4},
      {
        'buffer': 0,
        'byteOffset': positions.length * 4,
        'byteLength': indices.length * 2,
      },
    ],
    'accessors': [
      {
        'bufferView': 0,
        'componentType': 5126,
        'count': 8,
        'type': 'VEC3',
        'min': [-.4, -1, -.25],
        'max': [.4, 1, .25],
      },
      {
        'bufferView': 1,
        'componentType': 5123,
        'count': indices.length,
        'type': 'SCALAR',
      },
    ],
  };
  final json = utf8.encode(jsonEncode(doc));
  final jsonLength = (json.length + 3) & ~3;
  final header = ByteData(20 + jsonLength + 8 + bin.lengthInBytes);
  header.setUint32(0, 0x46546c67, Endian.little);
  header.setUint32(4, 2, Endian.little);
  header.setUint32(8, header.lengthInBytes, Endian.little);
  header.setUint32(12, jsonLength, Endian.little);
  header.setUint32(16, 0x4e4f534a, Endian.little);
  final bytes = header.buffer.asUint8List();
  bytes.fillRange(20, 20 + jsonLength, 0x20);
  bytes.setRange(20, 20 + json.length, json);
  header.setUint32(20 + jsonLength, bin.lengthInBytes, Endian.little);
  header.setUint32(24 + jsonLength, 0x004e4942, Endian.little);
  bytes.setRange(28 + jsonLength, bytes.length, bin.buffer.asUint8List());
  return bytes;
}

/// JSZip STORE 결과를 테스트에서만 읽는다. 운영 서버는 압축 형식 전체를 별도 검증한다.
Map<String, Uint8List> model3dStoredZip(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  final files = <String, Uint8List>{};
  var offset = 0;
  while (offset + 30 <= bytes.length &&
      data.getUint32(offset, Endian.little) == 0x04034b50) {
    if (data.getUint16(offset + 8, Endian.little) != 0)
      throw const FormatException('expected STORE');
    final size = data.getUint32(offset + 18, Endian.little);
    final nameLength = data.getUint16(offset + 26, Endian.little);
    final extraLength = data.getUint16(offset + 28, Endian.little);
    final start = offset + 30 + nameLength + extraLength;
    final name = utf8.decode(
      bytes.sublist(offset + 30, offset + 30 + nameLength),
    );
    files[name] = Uint8List.sublistView(bytes, start, start + size);
    offset = start + size;
  }
  return files;
}
