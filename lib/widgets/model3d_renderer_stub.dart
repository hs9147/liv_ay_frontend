import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../models/character_model3d.dart';

class Model3DRenderer extends StatelessWidget {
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
  Widget build(BuildContext context) => const SizedBox.shrink();
}
