part of 'ugc_creation_screen.dart';

// ─────────────────────────────────────────────────────────────────────────
// BGM 생성 바텀시트 + 미리듣기 플로팅 바
// ugc_creation_screen.dart 에서 그대로 분리 (동작 변경 없음)
// ─────────────────────────────────────────────────────────────────────────

class _BgmGenerationSheet extends StatefulWidget {
  final ApiClient apiClient;
  final WidgetRef ref;
  final String contentId;
  final String bgmType;
  final String? characterId;
  final String? characterName;
  final String? emotion;
  final void Function(String url, String title) onSuccess;

  const _BgmGenerationSheet({
    required this.apiClient,
    required this.ref,
    required this.contentId,
    required this.bgmType,
    this.characterId,
    this.characterName,
    this.emotion,
    required this.onSuccess,
  });

  @override
  State<_BgmGenerationSheet> createState() => _BgmGenerationSheetState();
}

class _BgmGenerationSheetState extends State<_BgmGenerationSheet> {
  bool _isLoadingPrompt = true;
  bool _isGeneratingBgm = false;
  String? _errorMsg;

  String _title = '';
  String _titleLocal = '';
  String _genre = '';
  String _genreLocal = '';
  String _style = '';
  String _styleLocal = '';
  String _mood = '';
  String _moodLocal = '';
  String _songStructure = '';
  String _songStructureLocal = '';
  String _englishPrompt = '';

  String? _generatedUrl;
  bool _isPlaying = false;

  Timer? _countdownTimer;
  int _elapsedSeconds = 0;

  @override
  void initState() {
    super.initState();
    _fetchPromptPlan();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    if (_isPlaying) {
      widget.ref.read(audioManagerProvider).stopBgm();
    }
    super.dispose();
  }

  String _safeString(dynamic val) {
    if (val == null) return '';
    if (val is List) {
      return val.map((e) => e.toString()).join(', ');
    }
    return val.toString();
  }

  String _formatPlanValue(String local, String eng) {
    if (local.isEmpty && eng.isEmpty) return '-';
    final locale = Localizations.localeOf(context).languageCode;
    if (locale == 'en') {
      return eng.isNotEmpty ? eng : local;
    } else {
      return local.isNotEmpty ? local : eng;
    }
  }

  Future<void> _fetchPromptPlan() async {
    setState(() {
      _isLoadingPrompt = true;
      _errorMsg = null;
    });
    try {
      Map<String, dynamic> result;
      if (widget.bgmType == 'theme') {
        result = await widget.apiClient.getThemeBgmPrompt(widget.contentId);
      } else {
        result = await widget.apiClient.getCharacterBgmPrompt(
          contentId: widget.contentId,
          characterId: widget.characterId!,
          emotion: widget.emotion!,
        );
      }

      setState(() {
        _title = _safeString(result['title']);
        _titleLocal = _safeString(result['title_local']);
        _genre = _safeString(result['genre']);
        _genreLocal = _safeString(result['genre_local']);
        _style = _safeString(result['style']);
        _styleLocal = _safeString(result['style_local']);
        _mood = _safeString(result['mood']);
        _moodLocal = _safeString(result['mood_local']);
        _songStructure = _safeString(result['song_structure']);
        _songStructureLocal = _safeString(result['song_structure_local']);
        _englishPrompt = _safeString(result['prompt']);
        _isLoadingPrompt = false;
      });
    } catch (e) {
      setState(() {
        _errorMsg = AppLocalizations.of(context).ugcBgmPlanGenerationFailed('$e');
        _isLoadingPrompt = false;
      });
    }
  }

  void _startComposition() async {
    setState(() {
      _isGeneratingBgm = true;
      _errorMsg = null;
      _elapsedSeconds = 0;
    });

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        _elapsedSeconds++;
      });
    });

    final String promptToSend = _englishPrompt;
    final String titleToSend = Localizations.localeOf(context).languageCode == 'en'
        ? (_title.isNotEmpty ? _title : _titleLocal)
        : (_titleLocal.isNotEmpty ? _titleLocal : _title);

    try {
      final result = await widget.apiClient.generateBgm(
        contentId: widget.contentId,
        bgmType: widget.bgmType,
        prompt: promptToSend,
        characterId: widget.characterId,
        emotion: widget.emotion,
        title: titleToSend,
      );

      _countdownTimer?.cancel();
      final url = result['audio_url'] as String;

      setState(() {
        _generatedUrl = url;
        _isGeneratingBgm = false;
      });

      widget.onSuccess(url, titleToSend);
      _togglePlayback();
    } catch (e) {
      _countdownTimer?.cancel();
      setState(() {
        _isGeneratingBgm = false;
        if (e.toString().contains('402') || e.toString().contains('INSUFFICIENT_GEM_BALANCE')) {
          _errorMsg = AppLocalizations.of(context).ugcBgmInsufficientGem;
        } else {
          _errorMsg = AppLocalizations.of(context).ugcBgmCompositionFailed('$e');
        }
      });
    }
  }

  void _togglePlayback() {
    if (_generatedUrl == null) return;
    final audio = widget.ref.read(audioManagerProvider);
    if (_isPlaying) {
      audio.stopBgm();
      setState(() => _isPlaying = false);
    } else {
      audio.playBgm(_generatedUrl!);
      setState(() => _isPlaying = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bool isTheme = widget.bgmType == 'theme';
    final emotionLabels = {
      '희': l10n.ugcEmotionJoy,
      '노': l10n.ugcEmotionAnger,
      '애': l10n.ugcEmotionSadness,
      '락': l10n.ugcEmotionPleasure,
    };
    final targetLabel = isTheme
        ? l10n.ugcBgmMainThemeLabel
        : '${widget.characterName} - ${emotionLabels[widget.emotion] ?? widget.emotion} BGM';

    return Container(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 32,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: context.colors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.ugcBgmComposerTitle,
              style: TextStyle(
                color: context.colors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              targetLabel,
              style: TextStyle(
                color: context.colors.accent,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            if (_errorMsg != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.colors.error.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: context.colors.error.withOpacity(0.3)),
                ),
                child: Text(
                  _errorMsg!,
                  style: TextStyle(color: context.colors.error, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (_isLoadingPrompt)
              Column(
                children: [
                  const SizedBox(height: 40),
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(
                    l10n.ugcBgmPlanningInProgress,
                    style: TextStyle(color: context.colors.textSecondary, fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 40),
                ],
              )
            else if (_isGeneratingBgm)
              Column(
                children: [
                  const SizedBox(height: 40),
                  const CircularProgressIndicator(strokeWidth: 4),
                  const SizedBox(height: 16),
                  Text(
                    l10n.ugcBgmComposingInProgress(_elapsedSeconds.toString()),
                    style: TextStyle(
                      color: context.colors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.ugcBgmComposingDetail,
                    style: TextStyle(color: context.colors.textTertiary, fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 40),
                ],
              )

            else if (_generatedUrl != null)
              Column(
                children: [
                  const SizedBox(height: 20),
                  Icon(Icons.check_circle_outline, color: context.colors.success, size: 64),
                  const SizedBox(height: 16),
                  Text(
                    l10n.ugcBgmGenerationComplete,
                    style: TextStyle(
                      color: context.colors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: context.colors.cardBgElevated,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.colors.divider),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildPlanRow(l10n.ugcBgmPlanSongTitle, _formatPlanValue(_titleLocal, _title)),
                        _buildPlanRow(l10n.ugcBgmPlanGenre, _formatPlanValue(_genreLocal, _genre)),
                        _buildPlanRow(l10n.ugcBgmPlanStyle, _formatPlanValue(_styleLocal, _style)),
                        _buildPlanRow(l10n.ugcBgmPlanMood, _formatPlanValue(_moodLocal, _mood)),
                        _buildPlanRow(l10n.ugcBgmPlanSongStructure, _formatPlanValue(_songStructureLocal, _songStructure)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.colors.accent,
                      foregroundColor: context.colors.textPrimary,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    ),
                    icon: Icon(_isPlaying ? Icons.stop : Icons.play_arrow),
                    label: Text(_isPlaying ? l10n.ugcBgmStopButton : l10n.ugcBgmListenButton),
                    onPressed: _togglePlayback,
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: context.colors.cardBgElevated,
                        foregroundColor: context.colors.textSecondary,
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: Text(l10n.complete),
                    ),
                  ),
                ],
              )
            else ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.colors.cardBgElevated,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.colors.divider),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildPlanRow(l10n.ugcBgmPlanSongTitle, _formatPlanValue(_titleLocal, _title)),
                    _buildPlanRow(l10n.ugcBgmPlanGenre, _formatPlanValue(_genreLocal, _genre)),
                    _buildPlanRow(l10n.ugcBgmPlanStyle, _formatPlanValue(_styleLocal, _style)),
                    _buildPlanRow(l10n.ugcBgmPlanMood, _formatPlanValue(_moodLocal, _mood)),
                    _buildPlanRow(l10n.ugcBgmPlanSongStructure, _formatPlanValue(_songStructureLocal, _songStructure)),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _fetchPromptPlan,
                      child: Text(l10n.ugcBgmReplanButton),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: context.colors.accent,
                        foregroundColor: context.colors.textPrimary,
                      ),
                      onPressed: _startComposition,
                      child: Text(l10n.ugcBgmComposeButton),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPlanRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 70,
            child: Text(
              label,
              style: TextStyle(
                color: context.colors.textTertiary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isNotEmpty ? value : '-',
              style: TextStyle(
                color: context.colors.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class BgmPreviewFloatingBar extends StatefulWidget {
  final AudioManager audioManager;

  const BgmPreviewFloatingBar({super.key, required this.audioManager});

  @override
  State<BgmPreviewFloatingBar> createState() => _BgmPreviewFloatingBarState();
}

class _BgmPreviewFloatingBarState extends State<BgmPreviewFloatingBar> {
  late final AudioPlayer _player;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  PlayerState? _playerState;
  StreamSubscription? _posSub;
  StreamSubscription? _stateSub;
  StreamSubscription? _durSub;

  @override
  void initState() {
    super.initState();
    _player = widget.audioManager.bgmPlayer;
    _position = _player.position;
    _duration = _player.duration ?? Duration.zero;
    _playerState = _player.playerState;

    _posSub = _player.positionStream.listen((p) {
      if (mounted) setState(() => _position = p);
    });
    _stateSub = _player.playerStateStream.listen((s) {
      if (mounted) setState(() => _playerState = s);
    });
    _durSub = _player.durationStream.listen((d) {
      if (mounted) setState(() => _duration = d ?? Duration.zero);
    });
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _stateSub?.cancel();
    _durSub?.cancel();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes;
    final seconds = d.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isPlaying = _playerState?.playing ?? false;
    final totalMs = _duration.inMilliseconds.toDouble();
    final currentMs = _position.inMilliseconds.toDouble();
    final maxSlider = totalMs > 0 ? totalMs : (currentMs > 0 ? currentMs : 1.0);
    final valueSlider = currentMs.clamp(0.0, maxSlider);

    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: context.colors.cardBgElevated.withOpacity(0.95),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.colors.divider),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.music_note, color: context.colors.accent, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.audioManager.previewLabel ??
                        AppLocalizations.of(context).ugcBgmPreviewTitle,
                    style: TextStyle(
                      color: context.colors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: Icon(Icons.close, color: context.colors.textDisabled, size: 20),
                  onPressed: () => widget.audioManager.stopBgm(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: Icon(
                    isPlaying ? Icons.pause_circle_filled : Icons.play_circle_filled,
                    color: context.colors.accent,
                    size: 32,
                  ),
                  onPressed: () {
                    if (isPlaying) {
                      _player.pause();
                    } else {
                      _player.play();
                    }
                  },
                ),
                const SizedBox(width: 8),
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: Icon(
                    Icons.stop_circle_outlined,
                    color: context.colors.textSecondary,
                    size: 32,
                  ),
                  onPressed: () => widget.audioManager.stopBgm(),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 3,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                      overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                      activeTrackColor: context.colors.accent,
                      inactiveTrackColor: context.colors.divider,
                      thumbColor: context.colors.accent,
                    ),
                    child: Slider(
                      min: 0.0,
                      max: maxSlider,
                      value: valueSlider,
                      onChanged: (v) {
                        _player.seek(Duration(milliseconds: v.toInt()));
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${_formatDuration(_position)} / ${_formatDuration(_duration)}',
                  style: TextStyle(
                    color: context.colors.textTertiary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
