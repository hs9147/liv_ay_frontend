// 렌더 중에만 여는 loopback 서버. Firebase 토큰/원격 API 주소는 JS에 전달하지 않는다.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import '../../models/character_model3d.dart';

typedef Model3DAssetLoader = Future<Uint8List> Function(String name);

class LocalModel3DRenderSession {
  LocalModel3DRenderSession._(
    this._server,
    this._model,
    this._hash,
    this._token,
    this._load,
    this.onProgress,
  ) {
    // caller가 result를 구독하기 전에 dispose돼도 unhandled error가 되지 않게 한다.
    unawaited(
      _result.future.then<void>((_) {}, onError: (Object _, StackTrace __) {}),
    );
    _server.listen((request) => unawaited(_handle(request)));
    _timeout = Timer(
      const Duration(minutes: 3),
      () => cancel('MODEL3D_RENDER_TIMEOUT'),
    );
  }

  static Future<LocalModel3DRenderSession> start(
    Uint8List model,
    String expectedHash, {
    Model3DAssetLoader? assetLoader,
    void Function(int)? onProgress,
  }) async {
    if (model.length < 20 ||
        model.length > model3dMaxGlbBytes ||
        sha256.convert(model).toString() != expectedHash) {
      throw const FormatException('MODEL3D_MODEL_CHANGED');
    }
    final header = ByteData.sublistView(model);
    if (header.getUint32(0, Endian.little) != 0x46546c67 ||
        header.getUint32(4, Endian.little) != 2 ||
        header.getUint32(8, Endian.little) != model.length) {
      throw const FormatException('MODEL3D_INVALID_GLB');
    }
    final random = Random.secure();
    final token = List.generate(
      32,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    return LocalModel3DRenderSession._(
      server,
      model,
      expectedHash,
      token,
      assetLoader ??
          (name) async => (await rootBundle.load(
            'assets/model3d/$name',
          )).buffer.asUint8List(),
      onProgress,
    );
  }

  final HttpServer _server;
  Uint8List _model;
  final String _hash, _token;
  final Model3DAssetLoader _load;
  final void Function(int)? onProgress;
  final _result = Completer<Model3DRenderResult>();
  Timer? _timeout;
  bool _closed = false;
  int _progress = 0;
  Uri get entryUrl =>
      Uri.parse('http://127.0.0.1:${_server.port}/$_token/index.html');
  Future<Model3DRenderResult> get result => _result.future;

  bool allowsNavigation(String url) {
    final uri = Uri.tryParse(url);
    return uri != null &&
        uri.scheme == 'http' &&
        uri.host == '127.0.0.1' &&
        uri.port == _server.port &&
        uri.path == '/$_token/index.html' &&
        uri.query.isEmpty &&
        uri.fragment.isEmpty;
  }

  Future<Uint8List> _read(HttpRequest request, int limit) async {
    if (request.contentLength > limit)
      throw const FormatException('MODEL3D_FILE_TOO_LARGE');
    final builder = BytesBuilder(copy: false);
    await for (final bytes in request) {
      if (builder.length + bytes.length > limit)
        throw const FormatException('MODEL3D_FILE_TOO_LARGE');
      builder.add(bytes);
    }
    return builder.takeBytes();
  }

  Future<void> _handle(HttpRequest request) async {
    try {
      final response = request.response;
      response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
      response.headers.set('X-Content-Type-Options', 'nosniff');
      response.headers.set('Referrer-Policy', 'no-referrer');
      response.headers.set(
        'Content-Security-Policy',
        "default-src 'none'; script-src 'self'; connect-src 'self'; img-src blob: data:; "
            "style-src 'none'; frame-src 'none'; object-src 'none'; base-uri 'none'; form-action 'none'",
      );
      final host = request.headers.value(HttpHeaders.hostHeader);
      final origin = request.headers.value('Origin');
      if (_closed ||
          host != '127.0.0.1:${_server.port}' ||
          (origin != null && origin != entryUrl.origin) ||
          !request.uri.path.startsWith('/$_token/')) {
        response.statusCode = 403;
        await response.close();
        return;
      }
      final name = request.uri.path.substring('/$_token/'.length);
      if (request.method == 'GET' &&
          (name == 'index.html' || name == 'renderer.js')) {
        response.headers.contentType = ContentType(
          name == 'index.html' ? 'text' : 'application',
          name == 'index.html' ? 'html' : 'javascript',
          charset: 'utf-8',
        );
        response.add(await _load(name));
      } else if (request.method == 'GET' && name == 'meta') {
        response.headers.contentType = ContentType.json;
        response.write(
          jsonEncode({'model_sha256': _hash, 'profile': model3dRenderProfile}),
        );
      } else if (request.method == 'GET' && name == 'model') {
        response.headers.contentType = ContentType('model', 'gltf-binary');
        response.add(_model);
      } else if (request.method == 'POST' && name == 'progress') {
        final data = jsonDecode(utf8.decode(await _read(request, 1024))) as Map;
        final count = data['count'];
        if (count is! int ||
            count != _progress + 1 ||
            count > 8 ||
            data['name'] != model3dRenderNames[count - 1]) {
          throw const FormatException('MODEL3D_INVALID_RENDER');
        }
        _progress = count;
        onProgress?.call(count);
      } else if (request.method == 'POST' && name == 'renders') {
        if (request.headers.contentType?.mimeType != 'application/zip' ||
            _progress != 8 ||
            _result.isCompleted) {
          throw const FormatException('MODEL3D_INVALID_RENDER_BUNDLE');
        }
        final zip = await _read(request, model3dMaxZipBytes);
        if (zip.length < 4 || zip[0] != 0x50 || zip[1] != 0x4b) {
          throw const FormatException('MODEL3D_INVALID_RENDER_BUNDLE');
        }
        _timeout?.cancel();
        _result.complete(Model3DRenderResult(zip));
      } else if (request.method == 'POST' && name == 'error') {
        final data = jsonDecode(utf8.decode(await _read(request, 1024))) as Map;
        final code = data['code'];
        cancel(
          code is String && RegExp(r'^MODEL3D_[A-Z_]+$').hasMatch(code)
              ? code
              : 'MODEL3D_RENDER_FAILED',
        );
      } else {
        response.statusCode = 404;
      }
      await response.close();
    } catch (_) {
      try {
        request.response.statusCode = 400;
        await request.response.close();
      } catch (_) {
        /* 화면 종료로 소켓이 먼저 닫혔을 수 있다. */
      }
      cancel('MODEL3D_LOCAL_BRIDGE_FAILED');
    }
  }

  void cancel([String code = 'MODEL3D_RENDER_CANCELLED']) {
    _timeout?.cancel();
    if (!_result.isCompleted) _result.completeError(FormatException(code));
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    cancel();
    _model = Uint8List(0);
    await _server.close(force: true);
  }
}
