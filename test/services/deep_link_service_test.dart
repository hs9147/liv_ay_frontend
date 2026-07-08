import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_frontend/services/deep_link_service.dart';

void main() {
  group('DeepLinkService Extraction Logic', () {
    final service = DeepLinkService.instance;

    group('extractRoomCodeForTest', () {
      test('extracts room code from host format (livay://join/ABC123)', () {
        final uri = Uri.parse('livay://join/ABC123');
        expect(service.extractRoomCodeForTest(uri), 'ABC123');
      });

      test('extracts room code from path format (livay:///join/ABC123)', () {
        final uri = Uri.parse('livay:///join/ABC123');
        expect(service.extractRoomCodeForTest(uri), 'ABC123');
      });

      test('extracts room code from query parameter (livay://join?code=ABC123)', () {
        final uri = Uri.parse('livay://join?code=ABC123');
        expect(service.extractRoomCodeForTest(uri), 'ABC123');
      });

      test('extracts room code from query parameter with path (livay:///join?code=ABC123)', () {
        final uri = Uri.parse('livay:///join?code=ABC123');
        expect(service.extractRoomCodeForTest(uri), 'ABC123');
      });

      test('converts extracted room code to uppercase', () {
        expect(service.extractRoomCodeForTest(Uri.parse('livay://join/abc123')), 'ABC123');
        expect(service.extractRoomCodeForTest(Uri.parse('livay:///join/abc123')), 'ABC123');
        expect(service.extractRoomCodeForTest(Uri.parse('livay://join?code=abc123')), 'ABC123');
      });

      test('returns null for missing room code in host format', () {
        final uri = Uri.parse('livay://join/');
        expect(service.extractRoomCodeForTest(uri), isNull);
      });

      test('returns null for missing room code in path format', () {
        final uri = Uri.parse('livay:///join/');
        expect(service.extractRoomCodeForTest(uri), isNull);
      });

      test('returns null for missing room code in query parameter', () {
        final uri = Uri.parse('livay://join?code=');
        expect(service.extractRoomCodeForTest(uri), isNull);
      });

      test('returns null for unrelated deep links', () {
        final uri = Uri.parse('livay://play/XYZ789');
        expect(service.extractRoomCodeForTest(uri), isNull);
      });
    });

    group('extractContentLinkForTest', () {
      test('extracts play link from host format (livay://play/<contentId>)', () {
        final uri = Uri.parse('livay://play/CONTENT_123');
        final result = service.extractContentLinkForTest(uri);
        expect(result, isNotNull);
        expect(result!.contentId, 'CONTENT_123');
        expect(result.mode, 'play');
      });

      test('extracts multi link from host format (livay://multi/<contentId>)', () {
        final uri = Uri.parse('livay://multi/CONTENT_123');
        final result = service.extractContentLinkForTest(uri);
        expect(result, isNotNull);
        expect(result!.contentId, 'CONTENT_123');
        expect(result.mode, 'multi');
      });

      test('extracts play link from path format (livay:///play/<contentId>)', () {
        final uri = Uri.parse('livay:///play/CONTENT_123');
        final result = service.extractContentLinkForTest(uri);
        expect(result, isNotNull);
        expect(result!.contentId, 'CONTENT_123');
        expect(result.mode, 'play');
      });

      test('extracts multi link from path format (livay:///multi/<contentId>)', () {
        final uri = Uri.parse('livay:///multi/CONTENT_123');
        final result = service.extractContentLinkForTest(uri);
        expect(result, isNotNull);
        expect(result!.contentId, 'CONTENT_123');
        expect(result.mode, 'multi');
      });

      test('returns null for missing content ID in host format', () {
        final uri = Uri.parse('livay://play/');
        expect(service.extractContentLinkForTest(uri), isNull);
      });

      test('returns null for missing content ID in path format', () {
        final uri = Uri.parse('livay:///play/');
        expect(service.extractContentLinkForTest(uri), isNull);
      });

      test('returns null for unrelated deep links', () {
        final uri = Uri.parse('livay://join/ABC123');
        expect(service.extractContentLinkForTest(uri), isNull);
      });
    });
  });
}
