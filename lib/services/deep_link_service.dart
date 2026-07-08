import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import '../core/api_client.dart';

class ContentLink {
  final String contentId;
  final String mode; // 'play' | 'multi'
  const ContentLink({required this.contentId, required this.mode});
}

class DeepLinkService {
  static final DeepLinkService _instance = DeepLinkService._();
  static DeepLinkService get instance => _instance;
  DeepLinkService._();

  final _appLinks = AppLinks();
  final _pendingRoomCodes = StreamController<String>.broadcast();
  Stream<String> get onRoomCode => _pendingRoomCodes.stream;
  String? _initialRoomCode;
  String? get initialRoomCode => _initialRoomCode;

  final _pendingContentLinks = StreamController<ContentLink>.broadcast();
  Stream<ContentLink> get onContentLink => _pendingContentLinks.stream;
  ContentLink? _initialContentLink;
  ContentLink? get initialContentLink => _initialContentLink;

  Future<void> init() async {
    final initial = await _appLinks.getInitialLink();
    if (initial != null) {
      _initialRoomCode = _extractRoomCode(initial);
      _initialContentLink = _extractContentLink(initial);
    }
    _appLinks.uriLinkStream.listen((uri) {
      final code = _extractRoomCode(uri);
      if (code != null) _pendingRoomCodes.add(code);
      final link = _extractContentLink(uri);
      if (link != null) _pendingContentLinks.add(link);
    });
  }

  void consumeInitial() => _initialRoomCode = null;
  void consumeInitialContentLink() => _initialContentLink = null;

  String? _extractRoomCode(Uri uri) {
    // livay://join/ABC123  → host == 'join', pathSegments == ['ABC123']
    // livay:///join/ABC123 → host == '',     pathSegments == ['join', 'ABC123']
    // livay://join?code=ABC123
    if (uri.host == 'join') {
      final seg = uri.pathSegments.firstOrNull;
      if (seg != null && seg.isNotEmpty) return seg.toUpperCase();
    } else if (uri.pathSegments.firstOrNull == 'join') {
      if (uri.pathSegments.length >= 2 && uri.pathSegments[1].isNotEmpty) {
        return uri.pathSegments[1].toUpperCase();
      }
    }
    final code = uri.queryParameters['code'];
    if ((uri.host == 'join' || uri.pathSegments.firstOrNull == 'join') &&
        code != null &&
        code.isNotEmpty) {
      return code.toUpperCase();
    }
    return null;
  }

  /// livay://play/<contentId>  → 싱글 플레이 바로 시작
  /// livay://multi/<contentId> → 멀티 로비로 이동
  ContentLink? _extractContentLink(Uri uri) {
    if (uri.host == 'play' || uri.host == 'multi') {
      final seg = uri.pathSegments.firstOrNull;
      if (seg != null && seg.isNotEmpty) {
        return ContentLink(contentId: seg, mode: uri.host);
      }
    } else if (uri.pathSegments.length >= 2 &&
        (uri.pathSegments[0] == 'play' || uri.pathSegments[0] == 'multi')) {
      if (uri.pathSegments[1].isNotEmpty) {
        return ContentLink(
          contentId: uri.pathSegments[1],
          mode: uri.pathSegments[0],
        );
      }
    }
    return null;
  }

  // 백엔드의 /play, /multi 리다이렉트 페이지를 거쳐 앱(livay://) 딥링크로 연결.
  // 앱 미설치 시에도 열리도록 https 링크로 공유한다.
  static String get _webBase =>
      ApiClient.baseUrl.replaceFirst(RegExp(r'/api/v1/?$'), '');

  static String buildInviteLink(String roomCode) => 'livay://join/$roomCode';
  static String buildPlayLink(String contentId) => '$_webBase/play/$contentId';
  static String buildMultiLink(String contentId) => '$_webBase/multi/$contentId';

  @visibleForTesting
  String? extractRoomCodeForTest(Uri uri) => _extractRoomCode(uri);

  @visibleForTesting
  ContentLink? extractContentLinkForTest(Uri uri) => _extractContentLink(uri);
}
