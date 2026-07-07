import 'dart:async';
import 'package:flutter/material.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';
import '../../core/theme/app_theme.dart';

class PomodoroScreen extends StatefulWidget {
  const PomodoroScreen({super.key});
  @override
  State<PomodoroScreen> createState() => _PomodoroScreenState();
}

class _PomodoroScreenState extends State<PomodoroScreen> {
  int _focus = 25, _rest = 5;
  int _remaining = 25 * 60;
  bool _running = false;
  bool _onBreak = false;
  int _rounds = 0;
  Timer? _timer;

  static const _presets = [(25, 5), (50, 10), (15, 3)];

  void _apply(int f, int r) {
    setState(() {
      _focus = f; _rest = r;
      _remaining = f * 60; _onBreak = false; _running = false;
      _timer?.cancel();
    });
  }

  void _toggle() {
    if (_running) {
      _timer?.cancel();
      setState(() => _running = false);
    } else {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        setState(() {
          _remaining--;
          if (_remaining <= 0) {
            _onBreak = !_onBreak;
            _remaining = (_onBreak ? _rest : _focus) * 60;
            if (!_onBreak) _rounds++;
          }
        });
      });
      setState(() => _running = true);
    }
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      _remaining = (_onBreak ? _rest : _focus) * 60;
      _running = false;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = (_onBreak ? _rest : _focus) * 60;
    final progress = 1 - (_remaining / total);
    final m = (_remaining ~/ 60).toString().padLeft(2, '0');
    final s = (_remaining % 60).toString().padLeft(2, '0');

    return Scaffold(
      appBar: AppBar(title: const Text('Pomodoro')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 24),
              Center(
                child: CircularPercentIndicator(
                  radius: 130, lineWidth: 14,
                  percent: progress.clamp(0.0, 1.0),
                  progressColor: _onBreak ? AppColors.success : AppColors.primary,
                  backgroundColor: AppColors.cardDark,
                  circularStrokeCap: CircularStrokeCap.round,
                  animation: true, animationDuration: 400,
                  center: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(_onBreak ? 'BREAK' : 'FOCUS',
                          style: const TextStyle(color: AppColors.textSecondary, letterSpacing: 3)),
                      const SizedBox(height: 8),
                      Text('$m:$s',
                          style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      Text('Round $_rounds',
                          style: const TextStyle(color: AppColors.textSecondary)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 32),
              Wrap(spacing: 8, alignment: WrapAlignment.center, children: [
                for (final p in _presets)
                  ChoiceChip(
                    label: Text('${p.$1}/${p.$2}'),
                    selected: _focus == p.$1 && _rest == p.$2,
                    onSelected: (_) => _apply(p.$1, p.$2),
                    showCheckmark: false,
                  ),
              ]),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _toggle,
                icon: Icon(_running ? Icons.pause_rounded : Icons.play_arrow_rounded),
                label: Text(_running ? 'Pause' : 'Start'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _reset,
                icon: const Icon(Icons.restart_alt_rounded),
                label: const Text('Reset'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
