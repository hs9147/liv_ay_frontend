import 'dart:async';
import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../models/multi_instance.dart';

class TurnTimerWidget extends StatefulWidget {
  final TimerState timerState;
  final int timeLimitSec;
  final bool isProcessing;
  // 행동 제출 완료 → 대기시간 바를 배경색 기준 반전 후 사라지게 한다.
  final bool submitted;

  const TurnTimerWidget({
    super.key,
    required this.timerState,
    required this.timeLimitSec,
    this.isProcessing = false,
    this.submitted = false,
  });

  @override
  State<TurnTimerWidget> createState() => _TurnTimerWidgetState();
}

class _TurnTimerWidgetState extends State<TurnTimerWidget>
    with SingleTickerProviderStateMixin {
  Timer? _ticker;
  double _elapsed = 0;
  late final AnimationController _fadeCtrl; // 0 = 표시, 1 = 사라짐

  @override
  void initState() {
    super.initState();
    _elapsed = widget.timerState.elapsed();
    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
      value: widget.submitted ? 1.0 : 0.0,
    );
    if (!widget.timerState.isPaused && !widget.isProcessing && !widget.submitted) {
      _startTicker();
    }
  }

  @override
  void didUpdateWidget(TurnTimerWidget old) {
    super.didUpdateWidget(old);
    // 제출 발생: 반전 색으로 잠시 보였다가 페이드아웃
    if (!old.submitted && widget.submitted) {
      _ticker?.cancel();
      _fadeCtrl.forward(from: 0);
      return;
    }
    if (widget.submitted) return;
    _elapsed = widget.timerState.elapsed();
    if (widget.timerState.isPaused || widget.isProcessing) {
      _ticker?.cancel();
    } else {
      _startTicker();
    }
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _elapsed = widget.timerState.elapsed());
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _fadeCtrl.dispose();
    super.dispose();
  }

  Color _invert(Color c) =>
      Color.fromARGB(c.alpha, 255 - c.red, 255 - c.green, 255 - c.blue);

  @override
  Widget build(BuildContext context) {
    // 제출 후: 배경색 반전 바 → 페이드아웃 → 사라짐
    if (widget.submitted) {
      final inverted = _invert(context.colors.scaffoldBg);
      return AnimatedBuilder(
        animation: _fadeCtrl,
        builder: (_, __) {
          if (_fadeCtrl.value >= 1.0) return const SizedBox.shrink();
          return Opacity(
            opacity: 1 - _fadeCtrl.value,
            child: SizedBox(
              height: 4,
              child: Container(color: inverted),
            ),
          );
        },
      );
    }

    final remaining = widget.timeLimitSec - _elapsed;
    final progress = (remaining / widget.timeLimitSec).clamp(0.0, 1.0);
    final color = progress > 0.5
        ? context.colors.success
        : progress > 0.25
            ? context.colors.warning
            : context.colors.error;

    return SizedBox(
      height: 4,
      child: widget.isProcessing
          ? LinearProgressIndicator(
              backgroundColor: context.colors.divider,
              color: context.colors.textDisabled,
            )
          : LinearProgressIndicator(
              value: progress,
              backgroundColor: context.colors.divider,
              valueColor: AlwaysStoppedAnimation(color),
            ),
    );
  }
}
