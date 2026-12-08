import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class AudioWaveBubble extends StatefulWidget {
  final int durationSeconds;
  final List<double>? waveform;
  final bool isMe;

  const AudioWaveBubble({
    super.key,
    required this.durationSeconds,
    this.waveform,
    required this.isMe,
  });

  @override
  State<AudioWaveBubble> createState() => _AudioWaveBubbleState();
}

class _AudioWaveBubbleState extends State<AudioWaveBubble> {
  bool _isPlaying = false;
  int _currentSecond = 0;
  Timer? _playbackTimer;

  @override
  void dispose() {
    _playbackTimer?.cancel();
    super.dispose();
  }

  void _togglePlayPause() {
    setState(() {
      _isPlaying = !_isPlaying;
    });

    if (_isPlaying) {
      _playbackTimer?.cancel();
      _playbackTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (_currentSecond >= widget.durationSeconds) {
          _playbackTimer?.cancel();
          setState(() {
            _isPlaying = false;
            _currentSecond = 0;
          });
        } else {
          setState(() {
            _currentSecond++;
          });
        }
      });
    } else {
      _playbackTimer?.cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    final defaultWave = [0.2, 0.4, 0.7, 0.9, 0.3, 0.6, 0.8, 1.0, 0.5, 0.7, 0.3, 0.8, 0.6, 0.4, 0.2];
    final wave = (widget.waveform != null && widget.waveform!.isNotEmpty) ? widget.waveform! : defaultWave;
    final progress = widget.durationSeconds > 0 ? (_currentSecond / widget.durationSeconds).clamp(0.0, 1.0) : 0.0;

    return Container(
      constraints: const BoxConstraints(maxWidth: 240),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: _togglePlayPause,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: widget.isMe ? AppTheme.accentCyan : AppTheme.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _isPlaying ? Icons.pause : Icons.play_arrow,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 32,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: List.generate(wave.length, (index) {
                      final itemProgress = (index + 1) / wave.length;
                      final isPlayed = itemProgress <= progress;
                      final barHeight = (wave[index] * 24.0).clamp(6.0, 26.0);

                      return Container(
                        width: 3,
                        height: barHeight,
                        decoration: BoxDecoration(
                          color: isPlayed
                              ? (widget.isMe ? AppTheme.accentCyan : AppTheme.primaryLight)
                              : AppTheme.textMuted.withOpacity(0.4),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      );
                    }),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '0:${_currentSecond.toString().padLeft(2, '0')} / 0:${widget.durationSeconds.toString().padLeft(2, '0')}',
                style: const TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Row(
                children: [
                  Icon(Icons.lock_rounded, size: 10, color: AppTheme.primaryLight),
                  SizedBox(width: 2),
                  Text(
                    '256-bit voice',
                    style: TextStyle(
                      color: AppTheme.primaryLight,
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
