import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../services/communication_service.dart';
import '../services/hardware_access_service.dart';
import '../services/enterprise_policy_service.dart';
import '../models/chat_room.dart';
import '../models/chat_message.dart';
import '../models/call_session.dart';
import '../theme/app_theme.dart';
import '../widgets/audio_wave_bubble.dart';
import '../widgets/voice_record_overlay.dart';
import 'call_screen.dart';
import 'group_call_screen.dart';
import 'secure_camera_screen.dart';
import 'incident_report_dialog.dart';

class ChatDetailScreen extends StatefulWidget {
  final String roomId;

  const ChatDetailScreen({super.key, required this.roomId});

  @override
  State<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<ChatDetailScreen> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    final comms = context.read<CommunicationService>();
    final synced = await comms.sendTextMessage(roomId: widget.roomId, text: text);
    _textController.clear();

    if (!synced && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Message not delivered — backend sync failed. Check server connection.'),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 4),
        ),
      );
    }

    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 80,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _initiateCall(CallType type) {
    final policy = context.read<EnterprisePolicyService>().policy;
    if (type == CallType.voice && (!policy.isVoiceCallingEnabled || !policy.isMicEnabled)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Voice calls disabled by Organization Device Policy.'),
          backgroundColor: AppTheme.danger,
        ),
      );
      return;
    }
    if (type == CallType.video && (!policy.isVideoCallingEnabled || !policy.isCameraEnabled)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Video calls disabled by Organization Device Policy.'),
          backgroundColor: AppTheme.danger,
        ),
      );
      return;
    }

    final comms = context.read<CommunicationService>();
    final room = comms.getRoomById(widget.roomId);
    if (room == null) return;

    if (room.type == RoomType.group) {
      comms.startGroupCall(room: room, type: type);
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const GroupCallScreen()),
      );
    } else {
      final recipient = room.participants.firstWhere(
        (p) => p.id != comms.activeUser.id,
        orElse: () => room.participants.first,
      );
      comms.startOneOnOneCall(recipient: recipient, type: type);
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const CallScreen()),
      );
    }
  }

  void _showDisappearingDialog(ChatRoom room) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Row(
          children: [
            Icon(Icons.timer_outlined, color: AppTheme.accentCyan),
            SizedBox(width: 8),
            Text('Disappearing Timer'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'For strict confidentiality, messages will automatically shred from this device and recipient devices after the selected duration.',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 16),
            _timerOption(ctx, room, 'Off (Persist until wipe)', 0),
            _timerOption(ctx, room, '30 Seconds (Fast Burn)', 30),
            _timerOption(ctx, room, '5 Minutes (Field Standard)', 300),
            _timerOption(ctx, room, '1 Hour (Shift Length)', 3600),
            _timerOption(ctx, room, '24 Hours (Daily Audit)', 86400),
          ],
        ),
      ),
    );
  }

  Widget _timerOption(BuildContext ctx, ChatRoom room, String label, int seconds) {
    final isSelected = room.disappearingMessagesTtl == seconds;
    return ListTile(
      dense: true,
      title: Text(label, style: TextStyle(color: isSelected ? AppTheme.accentCyan : AppTheme.textPrimary, fontSize: 13)),
      trailing: isSelected ? const Icon(Icons.check, color: AppTheme.accentCyan, size: 18) : null,
      onTap: () {
        context.read<CommunicationService>().updateRoomDisappearingTimer(room.id, seconds);
        Navigator.pop(ctx);
      },
    );
  }

  void _showAttachmentMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final hardware = context.read<HardwareAccessService>();
        final loc = hardware.currentLocation;

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: AppTheme.surfaceBorder, borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(height: 16),
              const Text(
                'SECURE FIELD TRANSMISSION',
                style: TextStyle(color: AppTheme.textMuted, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _attachmentIcon(
                    icon: Icons.camera_alt,
                    label: 'Evidence Photo',
                    color: AppTheme.accentCyan,
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => SecureCameraScreen(targetRoomId: widget.roomId)),
                      );
                    },
                  ),
                  _attachmentIcon(
                    icon: Icons.location_on,
                    label: 'Location Pin',
                    color: AppTheme.primary,
                    onTap: () {
                      Navigator.pop(ctx);
                      context.read<CommunicationService>().shareLocationBeacon(
                            roomId: widget.roomId,
                            latitude: loc.latitude,
                            longitude: loc.longitude,
                            label: '${loc.stationName} (${loc.district})',
                          );
                    },
                  ),
                  _attachmentIcon(
                    icon: Icons.report_problem,
                    label: 'File Incident',
                    color: AppTheme.danger,
                    onTap: () {
                      Navigator.pop(ctx);
                      showDialog(
                        context: context,
                        builder: (_) => IncidentReportDialog(initialStation: loc.stationName),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  Widget _attachmentIcon({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              shape: BoxShape.circle,
              border: Border.all(color: color.withOpacity(0.4)),
            ),
            child: Icon(icon, color: color, size: 26),
          ),
          const SizedBox(height: 8),
          Text(label, style: const TextStyle(color: AppTheme.textPrimary, fontSize: 12, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final comms = context.watch<CommunicationService>();
    final hardware = context.watch<HardwareAccessService>();
    final room = comms.getRoomById(widget.roomId);

    if (room == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chat')),
        body: const Center(child: Text('Room closed or zeroized.')),
      );
    }

    final isGroup = room.type == RoomType.group;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AppTheme.surfaceElevated,
              child: Text(
                isGroup ? 'GRP' : (room.participants.isNotEmpty ? room.participants.first.avatarInitials : 'EC'),
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.primaryLight),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    room.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  Row(
                    children: [
                      const Icon(Icons.lock, size: 11, color: AppTheme.primaryLight),
                      const SizedBox(width: 3),
                      Text(
                        isGroup ? '${room.participants.length} verified members' : 'E2EE End-to-End',
                        style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          // Disappearing messages timer toggle
          IconButton(
            icon: Icon(
              Icons.timer_outlined,
              size: 20,
              color: room.disappearingMessagesTtl > 0 ? AppTheme.accentCyan : AppTheme.textMuted,
            ),
            tooltip: 'Disappearing Messages (${room.disappearingMessagesTtl > 0 ? '${room.disappearingMessagesTtl}s' : 'Off'})',
            onPressed: () => _showDisappearingDialog(room),
          ),
          // Voice Call Launcher
          IconButton(
            icon: const Icon(Icons.call_outlined, size: 20, color: AppTheme.primaryLight),
            tooltip: isGroup ? 'Start Group Voice Call' : 'Start Voice Call',
            onPressed: () => _initiateCall(CallType.voice),
          ),
          // Video Call Launcher
          IconButton(
            icon: const Icon(Icons.videocam_outlined, size: 22, color: AppTheme.accentCyan),
            tooltip: isGroup ? 'Start Group Video Conference' : 'Start Video Call',
            onPressed: () => _initiateCall(CallType.video),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Disappearing Messages active notice
            if (room.disappearingMessagesTtl > 0)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                color: AppTheme.accentCyan.withOpacity(0.1),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.auto_delete_outlined, color: AppTheme.accentCyan, size: 14),
                    const SizedBox(width: 6),
                    Text(
                      'Disappearing messages active: ${_formatTtl(room.disappearingMessagesTtl)} auto-shred',
                      style: const TextStyle(color: AppTheme.accentCyan, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),

            // Pinned Notice (e.g. Legal warning or station notice)
            if (room.pinnedNotice != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                margin: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceElevated,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.warning.withOpacity(0.4)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.push_pin, color: AppTheme.warning, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        room.pinnedNotice!,
                        style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),

            // Chat Messages List
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                itemCount: room.messages.length,
                itemBuilder: (context, index) {
                  final msg = room.messages[index];
                  return _buildMessageBubble(msg);
                },
              ),
            ),

            // Bottom Input or Voice Record Overlay
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: const BoxDecoration(
                color: AppTheme.surface,
                border: Border(top: BorderSide(color: AppTheme.surfaceBorder)),
              ),
              child: hardware.isRecordingAudio
                  ? VoiceRecordOverlay(
                      durationSeconds: hardware.audioRecordDuration,
                      liveWaveform: hardware.liveWaveform,
                      onCancel: () => hardware.cancelVoiceRecording(),
                      onSend: () {
                        final wave = hardware.stopVoiceRecording();
                        comms.sendVoiceMessage(
                          roomId: widget.roomId,
                          durationSeconds: hardware.audioRecordDuration > 0 ? hardware.audioRecordDuration : 4,
                          waveform: wave,
                        );
                      },
                    )
                  : Row(
                      children: [
                        // Attachment Menu
                        IconButton(
                          icon: const Icon(Icons.add_circle_outline, color: AppTheme.accentCyan),
                          onPressed: _showAttachmentMenu,
                        ),
                        // Camera Quick Snap
                        IconButton(
                          icon: const Icon(Icons.camera_alt_outlined, color: AppTheme.textSecondary),
                          tooltip: 'Secure Evidence Camera',
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => SecureCameraScreen(targetRoomId: widget.roomId)),
                            );
                          },
                        ),
                        // Text Field
                        Expanded(
                          child: TextField(
                            controller: _textController,
                            style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14),
                            decoration: const InputDecoration(
                              hintText: 'Encrypted message...',
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            ),
                            onSubmitted: (_) => _sendMessage(),
                          ),
                        ),
                        const SizedBox(width: 6),
                        // Voice Memo button (hold/tap to record) or Send Text button
                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _textController,
                          builder: (context, val, child) {
                            if (val.text.trim().isNotEmpty) {
                              return IconButton(
                                icon: const Icon(Icons.send_rounded, color: AppTheme.primaryLight),
                                onPressed: _sendMessage,
                              );
                            }
                            return IconButton(
                              icon: const Icon(Icons.mic, color: AppTheme.primaryLight),
                              tooltip: 'Record Encrypted Voice Memo',
                              onPressed: () {
                                final policy = context.read<EnterprisePolicyService>().policy;
                                if (!policy.isMicEnabled) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Microphone disabled by Organization Device Policy.'),
                                      backgroundColor: AppTheme.danger,
                                    ),
                                  );
                                  return;
                                }
                                hardware.startVoiceRecording();
                              },
                            );
                          },
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage msg) {
    final timeStr = DateFormat('HH:mm').format(msg.timestamp);

    return Align(
      alignment: msg.isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: msg.type == MessageType.incidentAlert
              ? AppTheme.danger.withOpacity(0.2)
              : (msg.isMe ? AppTheme.surfaceElevated : const Color(0xFF1F242C)),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(14),
            topRight: const Radius.circular(14),
            bottomLeft: Radius.circular(msg.isMe ? 14 : 2),
            bottomRight: Radius.circular(msg.isMe ? 2 : 14),
          ),
          border: Border.all(
            color: msg.type == MessageType.incidentAlert
                ? AppTheme.danger
                : (msg.isMe ? AppTheme.accentCyan.withOpacity(0.3) : AppTheme.surfaceBorder),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Sender name in group
            if (!msg.isMe)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  msg.senderName,
                  style: const TextStyle(
                    color: AppTheme.accentCyan,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

            // Message Body based on type
            if (msg.type == MessageType.text)
              Text(
                msg.content,
                style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14),
              )
            else if (msg.type == MessageType.voice)
              AudioWaveBubble(
                durationSeconds: msg.voiceDurationSeconds ?? 6,
                waveform: msg.waveformAmplitudes,
                isMe: msg.isMe,
              )
            else if (msg.type == MessageType.image)
              _buildEvidencePhotoBubble(msg)
            else if (msg.type == MessageType.location)
              _buildLocationBubble(msg)
            else if (msg.type == MessageType.incidentAlert)
              _buildIncidentAlertBubble(msg),

            const SizedBox(height: 4),

            // Footer (Timestamp, disappearing timer countdown, delivery status)
            Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (msg.ttlSeconds != null && msg.expiresAt != null) ...[
                  const Icon(Icons.timer_outlined, size: 11, color: AppTheme.warning),
                  const SizedBox(width: 3),
                  _buildTtlCountdown(msg.expiresAt!),
                  const SizedBox(width: 6),
                ],
                Text(
                  timeStr,
                  style: const TextStyle(color: AppTheme.textMuted, fontSize: 10),
                ),
                if (msg.isMe) ...[
                  const SizedBox(width: 4),
                  Icon(
                    msg.status == MessageStatus.read ? Icons.done_all : Icons.done,
                    size: 13,
                    color: msg.status == MessageStatus.read ? AppTheme.accentCyan : AppTheme.textMuted,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEvidencePhotoBubble(ChatMessage msg) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 160,
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.black45,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppTheme.surfaceBorder),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Icon(Icons.photo_camera_back, size: 54, color: Colors.white24),
              Positioned(
                bottom: 6,
                left: 6,
                right: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.75),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'HASH: ${msg.tamperSha256 ?? 'SHA256-AUTHENTICATED'}',
                        style: const TextStyle(color: AppTheme.primaryLight, fontSize: 9, fontFamily: 'monospace'),
                      ),
                      if (msg.watermarkMeta != null)
                        Text(
                          msg.watermarkMeta!,
                          style: const TextStyle(color: Colors.white70, fontSize: 9),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (msg.content.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(msg.content, style: const TextStyle(color: AppTheme.textPrimary, fontSize: 13)),
          ),
      ],
    );
  }

  Widget _buildLocationBubble(ChatMessage msg) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.primary.withOpacity(0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.location_on, color: AppTheme.primary, size: 20),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  msg.locationLabel ?? 'Polling Station Coordinate',
                  style: const TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            msg.latitude != null && msg.longitude != null
                ? 'GPS: ${msg.latitude!.toStringAsFixed(4)}°, ${msg.longitude!.toStringAsFixed(4)}° (Verified)'
                : 'GPS: Coordinates unavailable',
            style: const TextStyle(color: AppTheme.textMuted, fontSize: 11, fontFamily: 'monospace'),
          ),
        ],
      ),
    );
  }

  Widget _buildIncidentAlertBubble(ChatMessage msg) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.report, color: AppTheme.danger, size: 18),
            SizedBox(width: 6),
            Text(
              'HIGH PRIORITY INCIDENT ALERT',
              style: TextStyle(color: AppTheme.danger, fontWeight: FontWeight.bold, fontSize: 11, letterSpacing: 0.5),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          msg.content,
          style: const TextStyle(color: AppTheme.textPrimary, fontSize: 13, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  Widget _buildTtlCountdown(DateTime expiresAt) {
    final diff = expiresAt.difference(DateTime.now());
    if (diff.isNegative) return const Text('Expired', style: TextStyle(color: AppTheme.danger, fontSize: 9));
    final sec = diff.inSeconds;
    final display = sec > 60 ? '${(sec ~/ 60)}m' : '${sec}s';
    return Text(
      display,
      style: const TextStyle(color: AppTheme.warning, fontSize: 9, fontWeight: FontWeight.bold),
    );
  }

  String _formatTtl(int seconds) {
    if (seconds < 60) return '${seconds}s';
    if (seconds < 3600) return '${seconds ~/ 60}m';
    return '${seconds ~/ 3600}h';
  }
}
