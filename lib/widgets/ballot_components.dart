import 'package:flutter/material.dart';
import '../theme/ballot_theme.dart';

/// Reusable BallotGuard UI components matching the HTML designs exactly.
/// Each component resolves light/dark tokens from the BuildContext.
library ballot_components;

/// --- Buttons ----------------------------------------------------------------

/// Primary filled button matching design: bg-primary, text-on-primary,
/// rounded-xl, minimum height 52px, full width.
class BallotPrimaryButton extends StatelessWidget {
  final VoidCallback onPressed;
  final Widget child;
  final bool enabled;

  const BallotPrimaryButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: enabled ? onPressed : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: colors.primary,
          foregroundColor: colors.onPrimary,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BallotRadius.xl),
          ),
        ),
        child: child,
      ),
    );
  }
}

/// Destructive button: bg-error, text-on-error, rounded-xl, full width.
class BallotDestructiveButton extends StatelessWidget {
  final VoidCallback onPressed;
  final Widget child;

  const BallotDestructiveButton({
    super.key,
    required this.onPressed,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: c.error,
          foregroundColor: c.onError,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BallotRadius.xl),
          ),
        ),
        child: child,
      ),
    );
  }

  BallotColors get colors => ballotColorsOf(this.context);
  BuildContext get context => throw UnimplementedError();
}

/// Secondary filled button: bg-secondary, text-on-secondary.
class BallotSecondaryButton extends StatelessWidget {
  final VoidCallback onPressed;
  final Widget child;

  const BallotSecondaryButton({
    super.key,
    required this.onPressed,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: c.secondary,
          foregroundColor: c.onSecondary,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BallotRadius.xl),
          ),
        ),
        child: child,
      ),
    );
  }

  BallotColors get colors => ballotColorsOf(this.context);
  BuildContext get context => throw UnimplementedError();
}

/// Icon button (small circle): used for back, attach, send, etc.
class BallotIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;
  final Color? backgroundColor;
  final Color? iconColor;
  final double size;
  final double iconSize;

  const BallotIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.backgroundColor,
    this.iconColor,
    this.size = 40,
    this.iconSize = 24,
  });

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    return Material(
      color: backgroundColor ?? c.surfaceContainerLow,
      borderRadius: BorderRadius.circular(BallotRadius.full),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(BallotRadius.full),
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          child: Icon(icon, size: iconSize, color: iconColor ?? c.primary),
        ),
      ),
    );
  }
}

/// Pill-shaped filter chip (selected state): bg-primary or outlined variant.
class BallotFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const BallotFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    final t = ballotTextOf(context, c.onSurface);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: BallotSpace.gutterMd,
          vertical: BallotSpace.gutterXs,
        ),
        decoration: BoxDecoration(
          color: selected ? c.primary : c.surfaceContainerLow,
          borderRadius: BorderRadius.circular(BallotRadius.full),
          border: selected
              ? null
              : Border.all(color: c.outlineVariant, width: 1),
        ),
        child: Text(
          label,
          style: t.labelMd.copyWith(
            color: selected ? c.onPrimary : c.onSurfaceVariant,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// Small action chip with icon + label (used in call docks).
class BallotActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final Color? activeColor;

  const BallotActionChip({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.activeColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    final t = ballotTextOf(context, c.onSurface);
    final bg = active ? (activeColor ?? c.primaryContainer) : c.surfaceContainerHigh;
    final fg = active ? (activeColor?.withOpacity(0.9) ?? c.onPrimaryContainer) : c.onSurface;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: BallotSpace.gutterMd,
          vertical: BallotSpace.gutterSm,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(BallotRadius.full),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: fg),
            const SizedBox(width: BallotSpace.gutterXs),
            Text(
              label,
              style: t.labelMd.copyWith(color: fg, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

/// --- Cards ------------------------------------------------------------------

/// Elevated card used for list items / room tiles.
class BallotCard extends StatelessWidget {
  final Widget child;
  final bool selected;

  const BallotCard({super.key, required this.child, this.selected = false});

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    return Container(
      decoration: BoxDecoration(
        color: c.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(BallotRadius.md),
        border: Border.all(
          color: selected ? c.primary : c.outlineVariant,
          width: selected ? 2 : 1,
        ),
      ),
      child: child,
    );
  }
}

/// --- App Bar ----------------------------------------------------------------

/// Top app bar matching the design: sticky, border-b, px-page-margin,
/// py-gutter-md, with leading, title/subtitle, and trailing actions.
class BallotAppBar extends StatelessWidget implements PreferredSizeWidget {
  final Widget? leading;
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Color? backgroundColor;

  const BallotAppBar({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.backgroundColor,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    final t = ballotTextOf(context, c.onSurface);
    return Container(
      color: backgroundColor ?? c.surface,
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: kToolbarHeight,
              padding: const EdgeInsets.symmetric(
                horizontal: BallotSpace.pageMargin,
              ),
              child: Row(
                children: [
                  if (leading != null) ...[
                    leading!,
                    const SizedBox(width: BallotSpace.gutterSm),
                  ],
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: t.titleLg.copyWith(
                            fontFamily: 'Archivo',
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle!,
                            style: t.monoSm.copyWith(color: c.onSurfaceVariant),
                          ),
                      ],
                    ),
                  ),
                  ...actions,
                ],
              ),
            ),
            if (context.mounted)
              Container(
                height: 1,
                color: c.outlineVariant,
              ),
          ],
        ),
      ),
    );
  }
}

/// --- Bottom Navigation ------------------------------------------------------

/// 3-tab bottom navigation (Comms / Calls / Vault).
class BallotBottomNav3 extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const BallotBottomNav3({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  static const _labels = ['Comms', 'Calls', 'Vault'];
  static const _icons = [Icons.chat, Icons.call, Icons.verified_user];

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    return Container(
      decoration: BoxDecoration(
        color: c.surfaceContainerLowest,
        border: Border(top: BorderSide(color: c.outlineVariant, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 72,
          child: Row(
            children: List.generate(3, (i) {
              final isActive = i == currentIndex;
              return Expanded(
                child: GestureDetector(
                  onTap: () => onTap(i),
                  child: Container(
                    color: isActive ? c.surfaceContainer : null,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(height: BallotSpace.gutterSm),
                        Icon(
                          _icons[i],
                          size: 22,
                          color: isActive ? c.primary : c.onSurfaceVariant,
                        ),
                        const SizedBox(height: BallotSpace.gutterXs),
                        Text(
                          _labels[i],
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.3,
                            color: isActive ? c.primary : c.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: BallotSpace.gutterXs),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

/// 6-tab bottom navigation (Comms / Calls / Cam / Radar / Admin / Vault).
class BallotBottomNav6 extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const BallotBottomNav6({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  static const _labels = ['Comms', 'Calls', 'Cam', 'Radar', 'Admin', 'Vault'];
  static const _icons = [
    Icons.chat,
    Icons.call,
    Icons.photo_camera,
    Icons.radar,
    Icons.admin_panel_settings,
    Icons.verified_user,
  ];

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    return Container(
      decoration: BoxDecoration(
        color: c.surfaceContainerLowest,
        border: Border(top: BorderSide(color: c.outlineVariant, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 72,
          child: Row(
            children: List.generate(6, (i) {
              final isActive = i == currentIndex;
              return Expanded(
                child: GestureDetector(
                  onTap: () => onTap(i),
                  child: Container(
                    color: isActive ? c.surfaceContainer : null,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(height: BallotSpace.gutterSm),
                        Icon(
                          _icons[i],
                          size: 22,
                          color: isActive ? c.primary : c.onSurfaceVariant,
                        ),
                        const SizedBox(height: BallotSpace.gutterXs),
                        Text(
                          _labels[i],
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                            color: isActive ? c.primary : c.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: BallotSpace.gutterXs),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

/// --- List Items -------------------------------------------------------------

/// Room list item: avatar + title/subtitle + trailing time + unread badge.
class BallotRoomListItem extends StatelessWidget {
  final Widget? avatar;
  final String title;
  final String? subtitle;
  final String time;
  final int unreadCount;
  final VoidCallback onTap;

  const BallotRoomListItem({
    super.key,
    this.avatar,
    required this.title,
    this.subtitle,
    required this.time,
    this.unreadCount = 0,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    final t = ballotTextOf(context, c.onSurface);
    return BallotCard(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: BallotSpace.gutterLg,
          vertical: BallotSpace.gutterMd,
        ),
        leading: avatar ?? const CircleAvatar(),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: t.titleMd.copyWith(fontFamily: 'Archivo', fontWeight: FontWeight.w600)),
            if (subtitle != null)
              Text(
                subtitle!,
                style: t.bodySm.copyWith(color: c.onSurfaceVariant),
              ),
          ],
        ),
        subtitle: Text(time, style: t.monoSm.copyWith(color: c.onSurfaceVariant)),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(time, style: t.monoSm.copyWith(color: c.onSurfaceVariant)),
            if (unreadCount > 0)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: BallotSpace.gutterXs,
                  vertical: BallotSpace.gutterXs,
                ),
                decoration: BoxDecoration(
                  color: c.primary,
                  borderRadius: BorderRadius.circular(BallotRadius.full),
                ),
                child: Text(
                  '$unreadCount',
                  style: t.labelMd.copyWith(color: c.onPrimary, fontSize: 10),
                ),
              ),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}

/// Contact list item with trailing voice/video call buttons.
class BallotContactListItem extends StatelessWidget {
  final Widget? avatar;
  final String name;
  final String? subtitle;
  final VoidCallback onVoice;
  final VoidCallback onVideo;

  const BallotContactListItem({
    super.key,
    this.avatar,
    required this.name,
    this.subtitle,
    required this.onVoice,
    required this.onVideo,
  });

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    final t = ballotTextOf(context, c.onSurface);
    return BallotCard(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: BallotSpace.gutterLg,
          vertical: BallotSpace.gutterMd,
        ),
        leading: avatar ?? const CircleAvatar(),
        title: Text(name, style: t.titleMd.copyWith(fontFamily: 'Archivo', fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle ?? '', style: t.bodySm.copyWith(color: c.onSurfaceVariant)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            BallotIconButton(
              icon: Icons.call,
              iconColor: c.primary,
              onPressed: onVoice,
              size: 40,
              iconSize: 22,
            ),
            const SizedBox(width: BallotSpace.gutterXs),
            BallotIconButton(
              icon: Icons.videocam,
              iconColor: c.primary,
              onPressed: onVideo,
              size: 40,
              iconSize: 22,
            ),
          ],
        ),
        onTap: onVoice,
      ),
    );
  }
}

/// Audit log list item: title + mono subtitle + trailing icon.
class BallotAuditListItem extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData trailingIcon;
  final Color? trailingColor;

  const BallotAuditListItem({
    super.key,
    required this.title,
    required this.subtitle,
    required this.trailingIcon,
    this.trailingColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    final t = ballotTextOf(context, c.onSurface);
    return BallotCard(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: BallotSpace.gutterLg,
          vertical: BallotSpace.gutterMd,
        ),
        title: Text(title, style: t.titleMd.copyWith(fontFamily: 'Archivo', fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle, style: t.monoSm.copyWith(color: c.onSurfaceVariant)),
        trailing: Icon(
          trailingIcon,
          size: 20,
          color: trailingColor ?? c.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Observer directory item (Admin Portal): name/subtitle + trailing role + Reset PIN / Revoke.
class BallotObserverListItem extends StatelessWidget {
  final String name;
  final String subtitle;
  final String role;
  final VoidCallback onResetPin;
  final VoidCallback onRevoke;

  const BallotObserverListItem({
    super.key,
    required this.name,
    required this.subtitle,
    required this.role,
    required this.onResetPin,
    required this.onRevoke,
  });

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    final t = ballotTextOf(context, c.onSurface);
    return BallotCard(
      child: Column(
        children: [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: BallotSpace.gutterLg,
              vertical: BallotSpace.gutterMd,
            ),
            title: Text(name, style: t.titleMd.copyWith(fontFamily: 'Archivo', fontWeight: FontWeight.w600)),
            subtitle: Text(subtitle, style: t.bodySm.copyWith(color: c.onSurfaceVariant)),
            trailing: Text(role, style: t.monoSm.copyWith(color: c.onSurfaceVariant)),
          ),
          const Divider(height: 1, indent: BallotSpace.gutterLg, endIndent: BallotSpace.gutterLg),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onResetPin,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: c.primary,
                    side: BorderSide(color: c.outlineVariant),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BallotRadius.sm)),
                    padding: const EdgeInsets.symmetric(vertical: BallotSpace.gutterXs),
                  ),
                  child: Text('Reset PIN', style: t.labelMd.copyWith(fontSize: 11)),
                ),
              ),
              const SizedBox(width: BallotSpace.gutterSm),
              Expanded(
                child: OutlinedButton(
                  onPressed: onRevoke,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: c.onErrorContainer,
                    side: BorderSide(color: c.errorContainer),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BallotRadius.sm)),
                    padding: const EdgeInsets.symmetric(vertical: BallotSpace.gutterXs),
                  ),
                  child: Text('Revoke Access', style: t.labelMd.copyWith(fontSize: 11)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// --- Switch / Toggle --------------------------------------------------------

/// Material-style toggle switch matching the design (h-7 w-12).
class BallotSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool enabled;

  const BallotSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    return Switch(
      value: value,
      onChanged: enabled ? onChanged : null,
      activeColor: c.secondary,
      inactiveTrackColor: c.surfaceVariant,
      inactiveThumbColor: c.surfaceContainerLowest,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

/// Toggle row: title/subtitle leading + trailing switch.
class BallotToggleRow extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool enabled;

  const BallotToggleRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    final t = ballotTextOf(context, c.onSurface);
    return Container(
      decoration: BoxDecoration(
        color: c.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(BallotRadius.md),
        border: Border.all(color: c.outlineVariant, width: 1),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: BallotSpace.gutterLg,
          vertical: BallotSpace.gutterLg,
        ),
        title: Text(title, style: t.titleMd.copyWith(fontFamily: 'Archivo', fontWeight: FontWeight.w600)),
        subtitle: subtitle != null
            ? Text(subtitle!, style: t.bodySm.copyWith(color: c.onSurfaceVariant))
            : null,
        trailing: BallotSwitch(value: value, onChanged: onChanged, enabled: enabled),
      ),
    );
  }
}

/// --- PIN Input --------------------------------------------------------------

/// 6-digit PIN dots + numeric keypad matching lock screen design.
class BallotPINInput extends StatefulWidget {
  final int digitCount;
  final ValueChanged<String> onComplete;
  final ValueChanged<int> onChanged;

  const BallotPINInput({
    super.key,
    this.digitCount = 6,
    required this.onComplete,
    this.onChanged,
  });

  @override
  State<BallotPINInput> createState() => _BallotPINInputState();
}

class _BallotPINInputState extends State<BallotPINInput> {
  String _pin = '';

  void _onDigit(String d) {
    if (_pin.length < widget.digitCount) {
      setState(() => _pin += d);
      widget.onChanged?.call(_pin.length);
      if (_pin.length == widget.digitCount) {
        widget.onComplete(_pin);
      }
    }
  }

  void _onBackspace() {
    if (_pin.isNotEmpty) {
      setState(() => _pin = _pin.substring(0, _pin.length - 1));
      widget.onChanged?.call(_pin.length);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    final t = ballotTextOf(context, c.onSurface);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // PIN dots
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(widget.digitCount, (i) {
            final isFilled = i < _pin.length;
            return Container(
              width: 20,
              height: 20,
              margin: const EdgeInsets.symmetric(horizontal: BallotSpace.gutterMd / 2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isFilled ? c.primary : Colors.transparent,
                border: Border.all(
                  color: isFilled ? c.primary : c.outline,
                  width: 1,
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: BallotSpace.gutterXl),
        // Keypad grid (3 columns)
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            childAspectRatio: 1,
            crossAxisSpacing: BallotSpace.gutterMd,
            mainAxisSpacing: BallotSpace.gutterMd,
          ),
          itemCount: 10,
          itemBuilder: (context, index) {
            final digit = index == 9 ? '0' : (index + 1).toString();
            return _KeypadButton(
              label: digit,
              onTap: () => _onDigit(digit),
              color: c.surfaceContainerLow,
              borderColor: c.outlineVariant,
              textColor: c.onSurface,
            );
          },
        ),
        const SizedBox(height: BallotSpace.gutterMd),
        // Row: fingerprint | 0 | backspace
        Row(
          children: [
            // Biometrics button
            Expanded(
              child: BallotIconButton(
                icon: BallotIcon.fingerprint,
                iconColor: c.secondary,
                backgroundColor: c.surfaceContainer,
                onPressed: () {},
                size: 56,
                iconSize: 26,
              ),
            ),
            const SizedBox(width: BallotSpace.gutterMd),
            // Zero
            Expanded(
              child: _KeypadButton(
                label: '0',
                onTap: () => _onDigit('0'),
                color: c.surfaceContainerLow,
                borderColor: c.outlineVariant,
                textColor: c.onSurface,
              ),
            ),
            const SizedBox(width: BallotSpace.gutterMd),
            // Backspace
            Expanded(
              child: BallotIconButton(
                icon: BallotIcon.backspace,
                iconColor: c.onSurfaceVariant,
                backgroundColor: c.surfaceContainer,
                onPressed: _onBackspace,
                size: 56,
                iconSize: 22,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _KeypadButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final Color color;
  final Color borderColor;
  final Color textColor;

  const _KeypadButton({
    required this.label,
    required this.onTap,
    required this.color,
    required this.borderColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    final t = ballotTextOf(context, textColor);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: borderColor, width: 1),
        ),
        child: Center(
          child: Text(
            label,
            style: t.titleLg.copyWith(
              fontFamily: 'Archivo',
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
        ),
      ),
    );
  }
}

/// --- SOS Banner -------------------------------------------------------------

/// SOS active banner: rounded-md, error-container, flex items-center.
class BallotSOSBanner extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onInspect;

  const BallotSOSBanner({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onInspect,
  });

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    final t = ballotTextOf(context, c.onErrorContainer);
    return Container(
      padding: const EdgeInsets.all(BallotSpace.gutterMd),
      decoration: BoxDecoration(
        color: c.errorContainer,
        borderRadius: BorderRadius.circular(BallotRadius.md),
      ),
      child: Row(
        children: [
          Icon(BallotIcon.emergencyShare, size: 22, color: c.error),
          const SizedBox(width: BallotSpace.gutterSm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: t.titleMd.copyWith(fontFamily: 'Archivo', fontWeight: FontWeight.w600)),
                Text(subtitle, style: t.monoSm.copyWith(fontSize: 11)),
              ],
            ),
          ),
          TextButton(
            onPressed: onInspect,
            style: TextButton.styleFrom(
              foregroundColor: c.error,
              padding: const EdgeInsets.symmetric(
                horizontal: BallotSpace.gutterSm,
                vertical: BallotSpace.gutterXs,
              ),
            ),
            child: Text('Inspect', style: t.labelMd.copyWith(fontSize: 11)),
          ),
        ],
      ),
    );
  }
}

/// --- Voice Bubble -----------------------------------------------------------

/// Voice message bubble with waveform bars + duration.
class BallotVoiceBubble extends StatelessWidget {
  final int durationSeconds;
  final bool isMe;
  final VoidCallback onPlay;

  const BallotVoiceBubble({
    super.key,
    required this.durationSeconds,
    required this.isMe,
    required this.onPlay,
  });

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    final isSelf = isMe;
    return Container(
      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.85),
      decoration: BoxDecoration(
        color: isSelf ? c.primary : c.surfaceContainerLow,
        borderRadius: BorderRadius.circular(BallotRadius.md),
        border: Border.all(
          color: isSelf ? c.primary : c.outlineVariant,
          width: 1,
        ),
      ),
      padding: const EdgeInsets.all(BallotSpace.gutterMd),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!isSelf) ...[
            BallotIconButton(
              icon: Icons.play_arrow,
              iconColor: isSelf ? c.onPrimary : c.onPrimary,
              backgroundColor: isSelf ? c.onPrimary : c.primary,
              onPressed: onPlay,
              size: 36,
              iconSize: 20,
            ),
            const SizedBox(width: BallotSpace.gutterMd),
          ],
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(9, (i) {
                  final heights = [6, 14, 10, 16, 8, 14, 6, 8, 12];
                  return Container(
                    width: 4,
                    height: heights[i].toDouble(),
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    decoration: BoxDecoration(
                      color: isSelf ? c.onPrimary : c.primary,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  );
                }),
              ),
              const SizedBox(height: BallotSpace.gutterXs),
              Text(
                '${durationSeconds ~/ 60}:${(durationSeconds % 60).toString().padLeft(2, '0')} · ${_formatTime()} UTC',
                style: TextStyle(
                  fontSize: 11,
                  fontFamily: 'Source Code Pro',
                  fontWeight: FontWeight.w500,
                  color: isSelf ? c.onPrimaryContainer : c.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatTime() {
    final now = DateTime.now();
    return '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  }
}

/// --- Evidence Photo ---------------------------------------------------------

/// Evidence photo card: image + SHA-256 hash + metadata below.
class BallotEvidencePhoto extends StatelessWidget {
  final ImageProvider image;
  final String caption;
  final String sha256;
  final String metadata;
  final VoidCallback? onTap;

  const BallotEvidencePhoto({
    super.key,
    required this.image,
    required this.caption,
    required this.sha256,
    required this.metadata,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    final t = ballotTextOf(context, c.onSurface);
    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 160,
            width: double.infinity,
            decoration: BoxDecoration(
              color: c.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(BallotRadius.sm),
              border: Border.all(color: c.outlineVariant, width: 1),
            ),
            child: Image(image: image, fit: BoxFit.cover),
          ),
          const SizedBox(height: BallotSpace.gutterXs),
          Text(caption, style: t.bodySm.copyWith(fontSize: 12)),
          const SizedBox(height: BallotSpace.gutterXs),
          Row(
            children: [
              Icon(Icons.verified, size: 12, color: c.primary),
              const SizedBox(width: BallotSpace.gutterXs),
              Text(
                'SHA256: $sha256  ·  $metadata',
                style: t.monoSm.copyWith(fontSize: 9),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// --- Location Beacon --------------------------------------------------------

/// Location beacon card: location icon + title + coordinates.
class BallotLocationBeacon extends StatelessWidget {
  final String title;
  final String coordinates;

  const BallotLocationBeacon({
    super.key,
    required this.title,
    required this.coordinates,
  });

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    final t = ballotTextOf(context, c.onSurface);
    return Container(
      padding: const EdgeInsets.all(BallotSpace.gutterMd),
      decoration: BoxDecoration(
        color: c.secondaryContainer,
        borderRadius: BorderRadius.circular(BallotRadius.md),
        border: Border.all(color: c.outlineVariant, width: 1),
      ),
      child: Row(
        children: [
          Icon(BallotIcon.myLocation, size: 22, color: c.secondary),
          const SizedBox(width: BallotSpace.gutterMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: t.titleMd.copyWith(fontFamily: 'Archivo', fontWeight: FontWeight.w600)),
                Text(coordinates, style: t.monoSm.copyWith(fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// --- Composer Bar -----------------------------------------------------------

/// Bottom composer bar: attach button + text input + send button.
class BallotComposerBar extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onAttach;
  final VoidCallback onSend;

  const BallotComposerBar({
    super.key,
    required this.controller,
    required this.onAttach,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    return Container(
      decoration: BoxDecoration(
        color: c.surfaceContainerLowest,
        border: Border(top: BorderSide(color: c.outlineVariant, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: BallotSpace.pageMargin,
            vertical: BallotSpace.gutterSm,
          ),
          child: Row(
            children: [
              BallotIconButton(
                icon: Icons.photo_camera,
                iconColor: c.primary,
                onPressed: onAttach,
                size: 40,
                iconSize: 22,
              ),
              const SizedBox(width: BallotSpace.gutterSm),
              Expanded(
                child: TextField(
                  controller: controller,
                  style: TextStyle(fontSize: 14, color: c.onSurface, fontFamily: 'Lato'),
                  decoration: InputDecoration(
                    hintText: 'Encrypted message...',
                    hintStyle: TextStyle(fontSize: 14, color: c.onSurfaceVariant, fontFamily: 'Lato'),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(BallotRadius.full),
                      borderSide: BorderSide(color: c.outlineVariant, width: 1),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(BallotRadius.full),
                      borderSide: BorderSide(color: c.outlineVariant, width: 1),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(BallotRadius.full),
                      borderSide: BorderSide(color: c.primary, width: 1.5),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: BallotSpace.gutterLg,
                      vertical: BallotSpace.gutterSm,
                    ),
                    filled: true,
                    fillColor: c.surfaceContainerLow,
                  ),
                ),
              ),
              const SizedBox(width: BallotSpace.gutterSm),
              BallotIconButton(
                icon: Icons.send,
                iconColor: c.onPrimary,
                backgroundColor: c.primary,
                onPressed: onSend,
                size: 40,
                iconSize: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// --- Radar ------------------------------------------------------------------

/// Concentric radar rings with optional center self-dot and child pins.
class BallotRadar extends StatelessWidget {
  final double size;
  final List<Widget> pins;
  final bool showSelfDot;

  const BallotRadar({
    super.key,
    this.size = 220,
    this.pins = const [],
    this.showSelfDot = true,
  });

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: c.secondary.withOpacity(0.6), width: 1),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Concentric rings
          for (int i = 1; i <= 4; i++)
            Container(
              width: size * (i / 4),
              height: size * (i / 4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: c.secondary.withOpacity(0.3), width: 1),
              ),
            ),
          // Crosshairs
          CustomPaint(
            size: Size.square(size),
            painter: _RadarCrosshairPainter(color: c.secondary.withOpacity(0.4)),
          ),
          if (showSelfDot)
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: c.secondary,
                shape: BoxShape.circle,
                border: Border.all(color: c.surface, width: 2),
              ),
            ),
          ...pins,
        ],
      ),
    );
  }
}

class _RadarCrosshairPainter extends CustomPainter {
  final Color color;
  _RadarCrosshairPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawLine(Offset(0, center.dy), Offset(size.width, center.dy), paint);
    canvas.drawLine(Offset(center.dx, 0), Offset(center.dx, size.height), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// --- Badge ------------------------------------------------------------------

/// Small pill badge (e.g. "1 Live", "Verified").
class BallotBadge extends StatelessWidget {
  final Widget leading;
  final String label;

  const BallotBadge({
    super.key,
    required this.leading,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    final t = ballotTextOf(context, c.onSecondaryContainer);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: BallotSpace.gutterSm,
        vertical: BallotSpace.gutterXs,
      ),
      decoration: BoxDecoration(
        color: c.secondaryContainer,
        borderRadius: BorderRadius.circular(BallotRadius.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          leading,
          const SizedBox(width: BallotSpace.gutterXs),
          Text(label, style: t.labelMd.copyWith(fontSize: 11)),
        ],
      ),
    );
  }
}

/// --- Section Header ---------------------------------------------------------

/// Section heading with optional trailing count/meta.
class BallotSectionHeader extends StatelessWidget {
  final String title;
  final String? trailing;

  const BallotSectionHeader({
    super.key,
    required this.title,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    final t = ballotTextOf(context, c.onSurface);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: t.titleMd.copyWith(fontFamily: 'Archivo', fontWeight: FontWeight.w600)),
        if (trailing != null)
          Text(trailing!, style: t.monoSm.copyWith(color: c.onSurfaceVariant, fontSize: 11)),
      ],
    );
  }
}
