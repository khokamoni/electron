import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class VoiceRecordOverlay extends StatelessWidget {
  final int durationSeconds;
  final List<double> liveWaveform;
  final VoidCallback onCancel;
  final VoidCallback onSend;

  const VoiceRecordOverlay({
    super.key,
    required this.durationSeconds,
    required this.liveWaveform,
    required this.onCancel,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.danger.withOpacity(0.5)),
      ),
      child: Row(
        children: [
          // Blinking recording dot
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.3, end: 1.0),
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeInOut,
            builder: (context, val, child) {
              return Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: AppTheme.danger.withOpacity(val),
                  shape: BoxShape.circle,
                ),
              );
            },
          ),
          const SizedBox(width: 8),
          Text(
            '0:${durationSeconds.toString().padLeft(2, '0')}',
            style: const TextStyle(
              color: AppTheme.danger,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
          const SizedBox(width: 12),
          // Live waveform bars
          Expanded(
            child: SizedBox(
              height: 24,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: liveWaveform.map((amp) {
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 1.5),
                    width: 2.5,
                    height: (amp * 22).clamp(4.0, 24.0),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryLight,
                      borderRadius: BorderRadius.circular(1.5),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(width: 12),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: AppTheme.textMuted),
            tooltip: 'Cancel Voice Memo',
            onPressed: onCancel,
          ),
          Container(
            decoration: const BoxDecoration(
              color: AppTheme.primary,
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
              tooltip: 'Send Encrypted Voice Memo',
              onPressed: onSend,
            ),
          ),
        ],
      ),
    );
  }
}
