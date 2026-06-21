import 'dart:async';
import 'package:app_links/app_links.dart';

class DeepLinkService {
  static final DeepLinkService _instance = DeepLinkService._();
  static DeepLinkService get instance => _instance;
  DeepLinkService._();

  final _appLinks = AppLinks();
  final _pendingRoomCodes = StreamController<String>.broadcast();
  Stream<String> get onRoomCode => _pendingRoomCodes.stream;
  String? _initialRoomCode;
  String? get initialRoomCode => _initialRoomCode;

  Future<void> init() async {
    final initial = await _appLinks.getInitialLink();
    if (initial != null) {
      _initialRoomCode = _extractRoomCode(initial);
    }
    _appLinks.uriLinkStream.listen((uri) {
      final code = _extractRoomCode(uri);
      if (code != null) _pendingRoomCodes.add(code);
    });
  }

  void consumeInitial() => _initialRoomCode = null;

  String? _extractRoomCode(Uri uri) {
    // livay://join/ABC123  → host == 'join', pathSegments == ['ABC123']
    // livay:///join/ABC123 → host == '',     pathSegments == ['join', 'ABC123']
    // livay://join?code=ABC123
    if (uri.host == 'join') {
      final seg = uri.pathSegments.firstOrNull;
      if (seg != null && seg.isNotEmpty) return seg.toUpperCase();
    } else if (uri.pathSegments.firstOrNull == 'join') {
      if (uri.pathSegments.length >= 2) return uri.pathSegments[1].toUpperCase();
    }
    final code = uri.queryParameters['code'];
    if ((uri.host == 'join' || uri.pathSegments.firstOrNull == 'join') &&
        code != null &&
        code.isNotEmpty) {
      return code.toUpperCase();
    }
    return null;
  }

  static String buildInviteLink(String roomCode) => 'livay://join/$roomCode';
}
