import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../models/character_model3d.dart';
import '../services/model3d/local_render_session.dart';

class Model3DRenderer extends StatefulWidget {
  const Model3DRenderer({
    super.key,
    required this.model,
    required this.sha256,
    required this.onResult,
    required this.onError,
    required this.onProgress,
  });
  final Uint8List model;
  final String sha256;
  final void Function(Model3DRenderResult) onResult;
  final void Function(Object) onError;
  final void Function(int) onProgress;
  @override
  State<Model3DRenderer> createState() => _Model3DRendererState();
}

class _Model3DRendererState extends State<Model3DRenderer>
    with WidgetsBindingObserver {
  LocalModel3DRenderSession? _session;
  WebViewController? _controller;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      if (defaultTargetPlatform != TargetPlatform.android &&
          defaultTargetPlatform != TargetPlatform.iOS) {
        throw const FormatException('MODEL3D_UNSUPPORTED_PLATFORM');
      }
      final session = await LocalModel3DRenderSession.start(
        widget.model,
        widget.sha256,
        onProgress: (count) {
          if (mounted) widget.onProgress(count);
        },
      );
      if (!mounted) {
        await session.close();
        return;
      }
      _session = session;
      final controller = WebViewController();
      _controller = controller;
      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) =>
              session.allowsNavigation(request.url)
              ? NavigationDecision.navigate
              : NavigationDecision.prevent,
          onWebResourceError: (error) {
            if (error.isForMainFrame == true)
              session.cancel('MODEL3D_WEBVIEW_FAILED');
          },
        ),
      );
      if (!mounted) return;
      setState(() {});
      // WKWebView가 Flutter platform view에 붙기 전 로딩하면 document.hidden이다.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      await controller.loadRequest(session.entryUrl);
      final result = await session.result;
      if (mounted) widget.onResult(result);
    } catch (error) {
      if (mounted) widget.onError(error);
    } finally {
      await _session?.close();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _session?.cancel();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // 페이지를 내리면 WKWebView/Android WebView의 GPU 컨텍스트도 함께 해제된다.
    unawaited(_controller?.loadHtmlString('<!doctype html><html></html>'));
    unawaited(_session?.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _controller == null
      ? const Center(child: CircularProgressIndicator())
      : WebViewWidget(controller: _controller!);
}
