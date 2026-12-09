import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/connection_service.dart';
import '../theme/app_theme.dart';

/// Persistent top-of-screen banner shown when the Self-Hosted backend is
/// unreachable. Field operators must never be left guessing whether an
/// encrypted message was transmitted or silently dropped.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final connection = context.watch<ConnectionService>();
    if (connection.isOnline) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      color: AppTheme.danger.withValues(alpha: 0.18),
      child: Row(
        children: [
          const Icon(Icons.cloud_off, color: AppTheme.danger, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'OFFLINE — Backend unreachable',
                  style: TextStyle(
                    color: AppTheme.danger,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Messages are queued locally and will sync once the server is reachable.',
                  style: const TextStyle(color: AppTheme.textMuted, fontSize: 10),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () {
              context.read<ConnectionService>().ensureConnected();
            },
            child: const Text(
              'RETRY',
              style: TextStyle(color: AppTheme.danger, fontSize: 10, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
