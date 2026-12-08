import 'package:flutter/material.dart';
import '../services/self_hosted_sync_service.dart';
import '../theme/app_theme.dart';
import 'recording_player_stub.dart' if (dart.library.js_interop) 'recording_player_web.dart';

/// Shared Admin dialog for listing and playing uploaded Exit Node audio/video recordings.
class NodeRecordingsDialog extends StatefulWidget {
  const NodeRecordingsDialog({super.key});

  @override
  State<NodeRecordingsDialog> createState() => _NodeRecordingsDialogState();
}

class _NodeRecordingsDialogState extends State<NodeRecordingsDialog> {
  final RecordingMediaPlayer _player = RecordingMediaPlayer();
  late Future<List<Map<String, dynamic>>> _recordingsFuture;
  String? _playingId;
  String? _loadingId;
  Widget? _videoPreview;

  @override
  void initState() {
    super.initState();
    _recordingsFuture = SelfHostedSyncService.instance.fetchNodeRecordings();
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _togglePlay(Map<String, dynamic> rec) async {
    final recId = rec['id'] as String? ?? '';
    if (recId.isEmpty) return;

    if (_playingId == recId) {
      _player.stop();
      setState(() {
        _playingId = null;
        _videoPreview = null;
      });
      return;
    }

    setState(() {
      _loadingId = recId;
      _videoPreview = null;
    });

    final bytes = await SelfHostedSyncService.instance.fetchNodeRecordingBytes(recId);
    if (!mounted) return;

    if (bytes == null || bytes.isEmpty) {
      setState(() => _loadingId = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not download recording from server.'),
          backgroundColor: AppTheme.danger,
        ),
      );
      return;
    }

    final isVid = rec['media_type'] == 'video';
    try {
      final preview = await _player.play(
        bytes: bytes,
        isVideo: isVid,
        onEnded: () {
          if (mounted) {
            setState(() {
              _playingId = null;
              _videoPreview = null;
            });
          }
        },
      );
      if (mounted) {
        setState(() {
          _loadingId = null;
          _playingId = recId;
          _videoPreview = preview;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loadingId = null);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Playback error: $e'),
            backgroundColor: AppTheme.warning,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppTheme.surface,
      title: const Text('Node Recordings'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_videoPreview != null) ...[
              _videoPreview!,
              const SizedBox(height: 10),
            ],
            SizedBox(
              height: 260,
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: _recordingsFuture,
                builder: (ctx, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final items = snap.data ?? [];
                  if (items.isEmpty) {
                    return const Center(
                      child: Text(
                        'No recordings uploaded yet.',
                        style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                      ),
                    );
                  }
                  return ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const Divider(color: AppTheme.surfaceBorder),
                    itemBuilder: (_, i) {
                      final rec = items[i];
                      final recId = rec['id'] as String? ?? '';
                      final isVid = rec['media_type'] == 'video';
                      final lens = rec['camera_lens'] != null
                          ? ' (${rec['camera_lens'].toString().toUpperCase()})'
                          : '';
                      final isPlaying = _playingId == recId;
                      final isLoading = _loadingId == recId;

                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          isVid ? Icons.videocam : Icons.graphic_eq,
                          color: isPlaying ? AppTheme.primaryLight : AppTheme.accentCyan,
                        ),
                        title: Text(
                          '${rec['device_id']} • ${isVid ? "VIDEO$lens" : "AUDIO"} (${rec['duration_seconds']}s)',
                          style: const TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          'SHA256: ${rec['sha256_hash']} • ${rec['size_bytes']} B',
                          style: const TextStyle(color: AppTheme.textMuted, fontSize: 10),
                        ),
                        trailing: isLoading
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : IconButton(
                                icon: Icon(
                                  isPlaying ? Icons.stop_circle : Icons.play_circle_fill,
                                  color: isPlaying ? AppTheme.danger : AppTheme.primaryLight,
                                  size: 26,
                                ),
                                tooltip: isPlaying ? 'Stop' : 'Play Recording',
                                onPressed: () => _togglePlay(rec),
                              ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            _player.stop();
            Navigator.pop(context);
          },
          child: const Text('Close', style: TextStyle(color: AppTheme.accentCyan)),
        ),
      ],
    );
  }
}
