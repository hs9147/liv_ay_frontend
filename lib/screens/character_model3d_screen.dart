import 'dart:async';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/api_client.dart';
import '../l10n/app_localizations.dart';
import '../models/character_model3d.dart';
import '../widgets/model3d_renderer.dart';

class CharacterModel3DScreen extends StatefulWidget {
  const CharacterModel3DScreen({
    super.key,
    required this.contentId,
    required this.characterId,
    required this.characterName,
    this.client,
    this.preferenceScope,
  });
  final String contentId, characterId, characterName;
  final ApiClient? client;
  final String? preferenceScope;
  @override
  State<CharacterModel3DScreen> createState() => _CharacterModel3DScreenState();
}

class _CharacterModel3DScreenState extends State<CharacterModel3DScreen>
    with WidgetsBindingObserver {
  final _jobId = TextEditingController();
  final _seed = TextEditingController(text: '0');
  CharacterModel3DJob? _job;
  bool _busy = false, _applied = false;
  String? _error;
  String _front = 'front';
  int _progress = 0;
  Uint8List? _model;
  CancelToken? _cancel;
  Completer<Model3DRenderResult>? _render;
  ApiClient get _api => widget.client ?? apiClient;
  String get _prefKey =>
      'model3d_job_${widget.preferenceScope ?? FirebaseAuth.instance.currentUser?.uid ?? "guest"}'
      '_${widget.contentId}_${widget.characterId}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_restore());
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted && _jobId.text.isEmpty)
      setState(() => _jobId.text = prefs.getString(_prefKey) ?? '');
  }

  Future<void> _accept(CharacterModel3DJob job) async {
    if (job.contentId != widget.contentId ||
        job.characterId != widget.characterId) {
      throw const FormatException('MODEL3D_WRONG_CHARACTER');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, job.id);
    if (mounted)
      setState(() {
        _job = job;
        _jobId.text = job.id;
        _applied = false;
      });
  }

  Future<void> _run(Future<void> Function(CancelToken) operation) async {
    if (_busy) return;
    final cancel = CancelToken();
    _cancel = cancel;
    setState(() {
      _busy = true;
      _error = null;
      _progress = 0;
    });
    try {
      await operation(cancel);
    } catch (error) {
      if (mounted && !cancel.isCancelled)
        setState(() {
          final underlying = error is DioException ? error.error : error;
          _error = underlying is ApiException
              ? underlying.code ?? 'MODEL3D_RENDER_FAILED'
              : underlying is FormatException
              ? underlying.message
              : 'MODEL3D_RENDER_FAILED';
        });
    } finally {
      if (mounted)
        setState(() {
          _busy = false;
          _model = null;
        });
      _cancel = null;
      _render = null;
    }
  }

  void _stop() {
    _cancel?.cancel('MODEL3D_RENDER_CANCELLED');
    final render = _render;
    if (render != null && !render.isCompleted)
      render.completeError(const FormatException('MODEL3D_RENDER_CANCELLED'));
    if (mounted) setState(() => _model = null);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _stop();
  }

  Future<void> _create() async {
    final l10n = AppLocalizations.of(context);
    final seed = int.tryParse(_seed.text);
    if (seed == null || seed < 0 || seed > 2147483647) {
      setState(() => _error = 'MODEL3D_INVALID_SEED');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.model3d('create')),
        content: Text(l10n.model3d('paidNotice')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(
      (cancel) async => _accept(
        await _api.createCharacterModel3D(
          contentId: widget.contentId,
          characterId: widget.characterId,
          seed: seed,
          cancelToken: cancel,
        ),
      ),
    );
  }

  Future<void> _renderJob() async {
    final job = _job;
    if (job == null || !job.canRender) return;
    await _run((cancel) async {
      final bytes = await _api.downloadCharacterModel3D(
        job.id,
        cancelToken: cancel,
      );
      if (!mounted || cancel.isCancelled) return;
      final completion = Completer<Model3DRenderResult>();
      _render = completion;
      setState(() => _model = bytes);
      final result = await completion.future;
      if (!mounted || cancel.isCancelled) return;
      setState(() => _model = null);
      await _accept(
        await _api.uploadCharacterModel3DRenders(
          job,
          result.zip,
          cancelToken: cancel,
        ),
      );
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cancel?.cancel();
    if (_render != null && !_render!.isCompleted)
      _render!.completeError(const FormatException('MODEL3D_RENDER_CANCELLED'));
    _jobId.dispose();
    _seed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final job = _job;
    final supported =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.model3d('title'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            widget.characterName,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(l10n.model3d('description')),
          if (!supported) Text(l10n.model3d('unsupported')),
          TextField(
            controller: _jobId,
            enabled: !_busy,
            decoration: InputDecoration(labelText: l10n.model3d('jobId')),
          ),
          FilledButton(
            onPressed: _busy
                ? null
                : () => _run(
                    (cancel) async => _accept(
                      await _api.getCharacterModel3D(
                        _jobId.text.trim(),
                        cancelToken: cancel,
                      ),
                    ),
                  ),
            child: Text(l10n.model3d('load')),
          ),
          ExpansionTile(
            title: Text(l10n.model3d('admin')),
            children: [
              TextField(
                controller: _seed,
                enabled: !_busy,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: l10n.model3d('seed')),
              ),
              OutlinedButton(
                onPressed: _busy ? null : _create,
                child: Text(l10n.model3d('create')),
              ),
            ],
          ),
          if (job != null) ...[
            SelectableText(job.id),
            Text(l10n.model3d('status_${job.status}')),
            if (!job.sourceCurrent) Text(l10n.model3d('stale')),
            if (job.errorCode != null) Text(l10n.model3dError(job.errorCode!)),
            if (['pending', 'generating', 'rendering'].contains(job.status))
              OutlinedButton(
                onPressed: _busy || !job.sourceCurrent
                    ? null
                    : () => _run(
                        (cancel) async => _accept(
                          await _api.advanceCharacterModel3D(
                            job.id,
                            cancelToken: cancel,
                          ),
                        ),
                      ),
                child: Text(l10n.model3d('advance')),
              ),
            Text(l10n.model3d('foreground')),
            FilledButton(
              onPressed: _busy || !supported || !job.canRender
                  ? null
                  : _renderJob,
              child: Text(l10n.model3d('render')),
            ),
            if (_model != null)
              SizedBox(
                height: 160,
                child: Model3DRenderer(
                  model: _model!,
                  sha256: job.modelSha256!,
                  onProgress: (count) {
                    if (mounted) setState(() => _progress = count);
                  },
                  onResult: (result) {
                    if (_render != null && !_render!.isCompleted)
                      _render!.complete(result);
                  },
                  onError: (error) {
                    if (_render != null && !_render!.isCompleted)
                      _render!.completeError(error);
                  },
                ),
              ),
            if (job.canApply) ...[
              Text(l10n.model3d('review')),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: model3dRenderNames
                    .map(
                      (name) => SizedBox(
                        width: 140,
                        child: Column(
                          children: [
                            Image.network(
                              job.renders[name]!,
                              width: 140,
                              height: 210,
                              cacheWidth: 280,
                              errorBuilder: (_, _, _) =>
                                  const Icon(Icons.broken_image),
                            ),
                            Text(l10n.model3d('view_$name')),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
              Wrap(
                spacing: 8,
                children: model3dViews
                    .map(
                      (view) => ChoiceChip(
                        label: Text(l10n.model3d('view_$view')),
                        selected: _front == view,
                        onSelected: _busy
                            ? null
                            : (_) => setState(() => _front = view),
                      ),
                    )
                    .toList(),
              ),
              FilledButton(
                onPressed: _busy
                    ? null
                    : () => _run((cancel) async {
                        await _api.applyCharacterModel3D(
                          job.id,
                          _front,
                          cancelToken: cancel,
                        );
                        if (mounted && !cancel.isCancelled)
                          setState(() => _applied = true);
                      }),
                child: Text(l10n.model3d('apply')),
              ),
              if (_applied) Text(l10n.model3d('applied')),
            ],
          ],
          if (_busy) ...[
            const LinearProgressIndicator(),
            Text('${l10n.model3d('progress')} $_progress / 8'),
            TextButton(onPressed: _stop, child: Text(l10n.cancel)),
          ],
          if (_error != null)
            Text(
              l10n.model3dError(_error!),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
    );
  }
}
