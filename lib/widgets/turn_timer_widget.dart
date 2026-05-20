import 'dart:async';
import 'package:flutter/material.dart';
import '../models/multi_instance.dart';

class TurnTimerWidget extends StatefulWidget {
  final TimerState timerState;
  final int timeLimitSec;
  final bool isProcessing;

  const TurnTimerWidget({
    super.key,
    required this.timerState,
    required this.timeLimitSec,
    this.isProcessing = false,
  });

  @override
  State<TurnTimerWidget> createState() => _TurnTimerWidgetState();
}

class _TurnTimerWidgetState extends State<TurnTimerWidget> {
  Timer? _ticker;
  double _elapsed = 0;

  @override
  void initState() {
    super.initState();
    _elapsed = widget.timerState.elapsed();
    if (!widget.timerState.isPaused && !widget.isProcessing) {
      _startTicker();
    }
  }

  @override
  void didUpdateWidget(TurnTimerWidget old) {
    super.didUpdateWidget(old);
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remaining = widget.timeLimitSec - _elapsed;
    final progress = (remaining / widget.timeLimitSec).clamp(0.0, 1.0);
    final color = progress > 0.5
        ? Colors.greenAccent
        : progress > 0.25
            ? Colors.orangeAccent
            : Colors.redAccent;

    return Container(
      height: 4,
      child: widget.isProcessing
          ? const LinearProgressIndicator(
              backgroundColor: Colors.white12,
              color: Colors.white38,
            )
          : LinearProgressIndicator(
              value: progress,
              backgroundColor: Colors.white12,
              valueColor: AlwaysStoppedAnimation(color),
            ),
    );
  }
}
