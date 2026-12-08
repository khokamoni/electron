import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class SecurityBadge extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool isSmall;

  const SecurityBadge({
    super.key,
    this.label = 'E2EE VERIFIED',
    this.icon = Icons.lock_outline,
    this.color = AppTheme.primary,
    this.isSmall = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isSmall ? 6 : 10,
        vertical: isSmall ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.4), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: isSmall ? 11 : 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: isSmall ? 10 : 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

class HardwarePrivacyIndicator extends StatelessWidget {
  final bool isCamActive;
  final bool isMicActive;
  final bool isGpsActive;

  const HardwarePrivacyIndicator({
    super.key,
    required this.isCamActive,
    required this.isMicActive,
    required this.isGpsActive,
  });

  @override
  Widget build(BuildContext context) {
    if (!isCamActive && !isMicActive && !isGpsActive) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.surfaceBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isCamActive) ...[
            _indicatorDot(Icons.videocam, AppTheme.accentCyan, 'CAM'),
            const SizedBox(width: 6),
          ],
          if (isMicActive) ...[
            _indicatorDot(Icons.mic, AppTheme.primaryLight, 'MIC'),
            const SizedBox(width: 6),
          ],
          if (isGpsActive)
            _indicatorDot(Icons.location_on, AppTheme.warning, 'GPS'),
        ],
      ),
    );
  }

  Widget _indicatorDot(IconData icon, Color color, String tip) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 3),
        Icon(icon, size: 12, color: color),
      ],
    );
  }
}
