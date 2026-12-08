import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../services/emergency_dispatch_service.dart';
import '../services/livekit_media_service.dart';
import '../models/live_device_feed.dart';
import '../theme/app_theme.dart';

class EmergencyDistressFeedDialog extends StatelessWidget {
  const EmergencyDistressFeedDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final dispatch = context.watch<EmergencyDispatchService>();
    final feeds = dispatch.activeFeeds;

    return Dialog(
      backgroundColor: AppTheme.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.danger, width: 2),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 650, maxWidth: 500),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Emergency Command Header
              Row(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: const BoxDecoration(
                      color: AppTheme.danger,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '🚨 HQ PASSIVE LIVE FEEDS (${feeds.length} ACTIVE)',
                      style: const TextStyle(
                        color: AppTheme.danger,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: AppTheme.textMuted, size: 20),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Live Sensor Monitoring (24/7/365): Audio & video are streamed when sensors activate or when remotely triggered by Admin.',
                style: TextStyle(color: AppTheme.textMuted, fontSize: 10),
              ),

              const SizedBox(height: 12),

              // Active Feeds List
              if (feeds.isEmpty)
                Container(
                  padding: const EdgeInsets.all(28),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceElevated,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Column(
                    children: [
                      Icon(Icons.shield_outlined, color: AppTheme.primaryLight, size: 40),
                      SizedBox(height: 8),
                      Text(
                        'ALL OBSERVER SENSORS QUIET',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'No microphones or cameras are currently active in the field. When an observer speaks into mic or opens camera, live feed appears here automatically.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.textMuted, fontSize: 10),
                      ),
                    ],
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: feeds.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final feed = feeds[index];
                      return _buildFeedCard(context, feed, dispatch);
                    },
                  ),
                ),

              const SizedBox(height: 12),

              // Bottom Dismiss
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close Feed Monitor', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeedCard(BuildContext context, LiveDeviceFeed feed, EmergencyDispatchService dispatch) {
    final startTimeStr = DateFormat('HH:mm:ss').format(feed.streamingSince);
    final isDispatched = feed.status == FeedStatus.aidDispatched;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDispatched ? AppTheme.accentCyan : AppTheme.danger.withValues(alpha: 0.6),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Device & Observer Identity Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            feed.observerName,
                            style: const TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.bold, fontSize: 13),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: isDispatched ? AppTheme.accentCyan.withValues(alpha: 0.2) : AppTheme.danger.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            isDispatched ? 'AID DISPATCHED' : 'LIVE UPLINK',
                            style: TextStyle(
                              color: isDispatched ? AppTheme.accentCyan : AppTheme.danger,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '${feed.stationName} • Streaming since $startTimeStr',
                      style: const TextStyle(color: AppTheme.textMuted, fontSize: 10),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 16, color: AppTheme.textMuted),
                tooltip: 'Mute/Dismiss Feed',
                onPressed: () => dispatch.closeFeed(feed.deviceId),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // Live Camera Stream Display (if video active)
          if (feed.isCameraActive) ...[
            Container(
              height: 130,
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.danger.withValues(alpha: 0.5)),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    color: const Color(0xFF141A22),
                    child: Builder(
                      builder: (context) {
                        final livekit = context.watch<LiveKitMediaService>();
                        final isSubscribedToThis = livekit.isConnected &&
                            livekit.activeRoomName == 'node_stream_${feed.deviceId}';
                        if (isSubscribedToThis && livekit.remoteVideoTracks.isNotEmpty) {
                          return lk.VideoTrackRenderer(livekit.remoteVideoTracks.first);
                        }
                        return Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.videocam, color: AppTheme.danger, size: 32),
                              const SizedBox(height: 4),
                              Text(
                                isSubscribedToThis
                                    ? 'LIVE AUDIO/VIDEO CONNECTED (${feed.deviceId})'
                                    : 'LIVE FIELD CAMERA UPLINK',
                                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              TextButton.icon(
                                icon: livekit.isConnecting
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.accentCyan),
                                      )
                                    : Icon(
                                        isSubscribedToThis ? Icons.stop_circle : Icons.play_circle_fill,
                                        size: 14,
                                        color: AppTheme.accentCyan,
                                      ),
                                label: Text(
                                  livekit.isConnecting
                                      ? 'Connecting LiveKit...'
                                      : (isSubscribedToThis ? 'Disconnect Live AV' : 'Connect Live AV Stream'),
                                  style: const TextStyle(color: AppTheme.accentCyan, fontSize: 10),
                                ),
                                onPressed: livekit.isConnecting
                                    ? null
                                    : () async {
                                        if (isSubscribedToThis) {
                                          await livekit.disconnect();
                                        } else {
                                          final ok = await livekit.subscribeToNodeFeed(feed.deviceId);
                                          if (!ok && context.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'Could not connect to LiveKit stream. Check LiveKit URL in Server Config (use ws://localhost:7880 in Chrome).',
                                                ),
                                                backgroundColor: AppTheme.danger,
                                              ),
                                            );
                                          }
                                        }
                                      },
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  Positioned(
                    top: 6,
                    left: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(3)),
                      child: const Row(
                        children: [
                          Icon(Icons.fiber_manual_record, color: Colors.white, size: 7),
                          SizedBox(width: 3),
                          Text('LIVE OPTICS', style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Live Mic Hot-Channel VU Meter (if mic active)
          if (feed.isMicActive) ...[
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.black45,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.primaryLight.withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.mic, color: AppTheme.warning, size: 14),
                          SizedBox(width: 4),
                          Text(
                            'HOT-MIC AUDIO STREAM (LISTENING)',
                            style: TextStyle(color: AppTheme.warning, fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      Text(
                        feed.liveAudioLevel > 0.65 ? 'SPEECH DETECTED' : 'AMBIENT AUDIO',
                        style: TextStyle(
                          color: feed.liveAudioLevel > 0.65 ? AppTheme.danger : AppTheme.textMuted,
                          fontSize: 8,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 18,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: List.generate(24, (i) {
                        final factor = (i % 6 + 1) / 6.0;
                        final barHeight = (feed.liveAudioLevel * factor * 16).clamp(3.0, 18.0);
                        return Container(
                          width: 3,
                          height: barHeight,
                          decoration: BoxDecoration(
                            color: feed.liveAudioLevel > 0.6 ? AppTheme.danger : AppTheme.primaryLight,
                            borderRadius: BorderRadius.circular(1.5),
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],

          // Dispatch Notes if already sent
          if (isDispatched && feed.dispatchNotes != null) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: Text(
                '✅ ${feed.dispatchNotes}',
                style: const TextStyle(color: AppTheme.accentCyan, fontSize: 10, fontStyle: FontStyle.italic),
              ),
            ),
          ],

          // GPS and Rapid Aid Button
          Row(
            children: [
              Expanded(
                child: Text(
                  'GPS: ${feed.latitude.toStringAsFixed(4)}, ${feed.longitude.toStringAsFixed(4)}',
                  style: const TextStyle(color: AppTheme.textMuted, fontSize: 10, fontFamily: 'monospace'),
                ),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: isDispatched ? AppTheme.primary : AppTheme.danger,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  minimumSize: Size.zero,
                ),
                icon: Icon(isDispatched ? Icons.check : Icons.local_police, size: 14),
                label: Text(
                  isDispatched ? 'AID EN ROUTE' : 'DISPATCH RAPID AID',
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                ),
                onPressed: () {
                  dispatch.dispatchAid(
                    feed.deviceId,
                    'Rapid Response Unit deployed to ${feed.stationName} (${feed.latitude.toStringAsFixed(4)}, ${feed.longitude.toStringAsFixed(4)})',
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('🚨 Emergency Unit dispatched to ${feed.observerName} at ${feed.stationName}'),
                      backgroundColor: AppTheme.danger,
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
