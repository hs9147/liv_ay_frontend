import 'dart:typed_data';

const model3dRenderProfile = 'three-186-v1';
const model3dMaxGlbBytes = 32 * 1024 * 1024;
const model3dMaxZipBytes = 16 * 1024 * 1024;
const model3dViews = ['front', 'left', 'back', 'right'];
const model3dRenderNames = [
  'front',
  'front_closeup',
  'left',
  'left_closeup',
  'back',
  'back_closeup',
  'right',
  'right_closeup',
];

class CharacterModel3DJob {
  const CharacterModel3DJob({
    required this.id,
    required this.contentId,
    required this.characterId,
    required this.status,
    required this.sourceCurrent,
    this.renderer,
    this.profile,
    this.modelSha256,
    this.errorCode,
    this.renders = const {},
  });

  factory CharacterModel3DJob.fromJson(Map<String, dynamic> json) =>
      CharacterModel3DJob(
        id: json['job_id'] as String,
        contentId: json['content_id'] as String,
        characterId: json['character_id'] as String,
        status: json['status'] as String,
        sourceCurrent: json['source_current'] == true,
        renderer: json['renderer'] as String?,
        profile: json['render_version'] as String?,
        modelSha256: json['model_sha256'] as String?,
        errorCode: json['error_code'] as String?,
        renders: Map<String, String>.from(json['renders'] as Map? ?? {}),
      );

  final String id, contentId, characterId, status;
  final bool sourceCurrent;
  final String? renderer, profile, modelSha256, errorCode;
  final Map<String, String> renders;
  bool get canRender =>
      status == 'awaiting_client_render' &&
      sourceCurrent &&
      renderer == 'client' &&
      profile == model3dRenderProfile &&
      modelSha256 != null;
  bool get canApply =>
      status == 'ready' &&
      sourceCurrent &&
      model3dRenderNames.every((name) => renders.containsKey(name));
}

class Model3DRenderResult {
  const Model3DRenderResult(this.zip);
  final Uint8List zip;
}
