import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api_client.dart';

final imageStylesProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  try {
    final res = await apiClient.getImageStyles();
    final list = (res['styles'] as List?)?.cast<Map<String, dynamic>>();
    if (list != null && list.isNotEmpty) return list;
  } catch (_) {}
  return const [];
});
