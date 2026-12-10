import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/communication_service.dart';
import '../services/hardware_access_service.dart';
import '../services/security_service.dart';
import '../models/incident_report.dart';
import '../theme/ballot_theme.dart';
import '../widgets/ballot_components.dart';

enum IncidentCategory {
  voterIntimidation,
  ballotTampering,
  votingMachineFailure,
  boothCapturing,
  unauthorizedPollingOfficial,
  countingIrregularity,
}

enum IncidentSeverity { low, medium, high, critical }

class IncidentReportDialog extends StatefulWidget {
  final String? initialStation;

  const IncidentReportDialog({super.key, this.initialStation});

  @override
  State<IncidentReportDialog> createState() => _IncidentReportDialogState();
}

class _IncidentReportDialogState extends State<IncidentReportDialog> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  late final TextEditingController _stationController;

  IncidentCategory _selectedCategory = IncidentCategory.voterIntimidation;
  IncidentSeverity _selectedSeverity = IncidentSeverity.high;

  @override
  void initState() {
    super.initState();
    _stationController = TextEditingController(text: widget.initialStation ?? 'Precinct-14');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _stationController.dispose();
    super.dispose();
  }

  void _submitIncident() {
    final title = _titleController.text.trim();
    if (title.isEmpty) return;

    final hardware = context.read<HardwareAccessService>();
    final sec = context.read<SecurityService>();
    final comms = context.read<CommunicationService>();
    final loc = hardware.currentLocation;
    final now = DateTime.now();

    final activeUser = sec.currentUser ?? comms.activeUser;

    final hash = sec.generateEvidenceHash(
      rawContent: '$title|$_descriptionController',
      stationId: _stationController.text.trim(),
      agentId: activeUser.id,
      timestamp: now,
    );

    final incident = IncidentReport(
      id: 'INC-${now.millisecondsSinceEpoch.toString().substring(7)}',
      title: title,
      category: _selectedCategory,
      severity: _selectedSeverity,
      description: _descriptionController.text.trim(),
      pollingStation: _stationController.text.trim(),
      latitude: loc.latitude,
      longitude: loc.longitude,
      reporterId: activeUser.id,
      reporterName: activeUser.name,
      timestamp: now,
      tamperSha256: hash,
      hasPhotoEvidence: false,
      isDispatched: true,
    );

    comms.addIncidentReport(incident);

    // Also dispatch to HQ Command group chat automatically
    comms.sendTextMessage(
      roomId: 'room_hq_command',
      text: '⚠️ URGENT INCIDENT FILED [${_selectedSeverity.name.toUpperCase()}]: $title at ${_stationController.text}. Desc: ${_descriptionController.text.trim()}',
    );

    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('✅ Incident recorded and dispatched to Central Legal Command.'),
        backgroundColor: Color(0xFF2EA043),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    final t = ballotTextOf(context, c.onSurface);

    return Dialog(
      backgroundColor: c.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BallotRadius.lg),
        side: BorderSide(color: c.surfaceBorder),
      ),
      child: Container(
        padding: const EdgeInsets.all(BallotSpace.gutterLg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Dialog Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'File Election Incident',
                        style: t.headlineMd.copyWith(fontFamily: 'Archivo', fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: BallotSpace.gutterXs),
                      Text(
                        'PRECINCT-14 · AUTO-DISPATCH HQ',
                        style: t.monoSm.copyWith(color: c.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                BallotIconButton(
                  icon: BallotIcon.close,
                  iconColor: c.onSurfaceVariant,
                  onPressed: () => Navigator.pop(context),
                  size: 36,
                  iconSize: 20,
                ),
              ],
            ),
            const SizedBox(height: BallotSpace.gutterLg),

            // Incident Category
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Incident Category',
                  style: t.labelMd.copyWith(color: c.onSurface),
                ),
                const SizedBox(height: BallotSpace.gutterXs),
                DropdownButtonFormField<IncidentCategory>(
                  value: _selectedCategory,
                  dropdownColor: c.surfaceElevated,
                  decoration: const InputDecoration(isDense: true),
                  items: const [
                    DropdownMenuItem(
                      value: IncidentCategory.voterIntimidation,
                      child: Text('Voter Intimidation / Coercion', style: TextStyle(fontSize: 12)),
                    ),
                    DropdownMenuItem(
                      value: IncidentCategory.ballotTampering,
                      child: Text('Ballot Box Tampering / Broken Seals', style: TextStyle(fontSize: 12)),
                    ),
                    DropdownMenuItem(
                      value: IncidentCategory.votingMachineFailure,
                      child: Text('Voting Machine / EVM Failure', style: TextStyle(fontSize: 12)),
                    ),
                    DropdownMenuItem(
                      value: IncidentCategory.boothCapturing,
                      child: Text('Booth Infiltration / Blockade', style: TextStyle(fontSize: 12)),
                    ),
                    DropdownMenuItem(
                      value: IncidentCategory.unauthorizedPollingOfficial,
                      child: Text('Unauthorized Personnel Present', style: TextStyle(fontSize: 12)),
                    ),
                    DropdownMenuItem(
                      value: IncidentCategory.countingIrregularity,
                      child: Text('Counting / Result Sheet Discrepancy', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedCategory = val);
                  },
                ),
              ],
            ),

            const SizedBox(height: BallotSpace.gutterMd),

            // Severity Selector
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Severity Level',
                  style: t.labelMd.copyWith(color: c.onSurface),
                ),
                const SizedBox(height: BallotSpace.gutterXs),
                Row(
                  children: [
                    Expanded(
                      child: _severityButton('Low', IncidentSeverity.low, c.surfaceContainerLow, c.onSurface, c.surfaceBorder),
                    ),
                    const SizedBox(width: BallotSpace.gutterSm),
                    Expanded(
                      child: _severityButton('High', IncidentSeverity.high, c.tertiaryContainer, c.onTertiaryContainer, c.tertiary),
                    ),
                    const SizedBox(width: BallotSpace.gutterSm),
                    Expanded(
                      child: _severityButton('Critical', IncidentSeverity.critical, c.error, c.onError, null),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: BallotSpace.gutterMd),

            // Notes
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Field Summary',
                  style: t.labelMd.copyWith(color: c.onSurface),
                ),
                const SizedBox(height: BallotSpace.gutterXs),
                TextField(
                  controller: _descriptionController,
                  maxLines: 3,
                  style: const TextStyle(fontSize: 13, color: Color(0xFFF0F6FC)),
                  decoration: InputDecoration(
                    hintText: 'Describe observed irregularity...',
                    hintStyle: const TextStyle(color: Color(0xFF8B949E), fontSize: 13),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(BallotRadius.md),
                      borderSide: BorderSide(color: c.surfaceBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(BallotRadius.md),
                      borderSide: BorderSide(color: c.surfaceBorder),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(BallotRadius.md),
                      borderSide: BorderSide(color: c.primary, width: 1.5),
                    ),
                    filled: true,
                    fillColor: c.surfaceContainerLow,
                  ),
                ),
              ],
            ),

            const SizedBox(height: BallotSpace.gutterMd),

            // Attached Evidence Hash
            Container(
              padding: const EdgeInsets.all(BallotSpace.gutterMd),
              decoration: BoxDecoration(
                color: c.secondaryContainer,
                borderRadius: BorderRadius.circular(BallotRadius.md),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'ATTACHED EVIDENCE HASH',
                          style: t.labelMd.copyWith(color: c.onSecondaryContainer),
                        ),
                        const SizedBox(height: BallotSpace.gutterXs),
                        Text(
                          'SHA256: 9f8a4b2c…7d1e31c4',
                          style: t.monoSm.copyWith(color: c.onSecondaryContainer),
                        ),
                      ],
                    ),
                  ),
                  Icon(BallotIcon.verifiedUser, size: 20, color: c.primary),
                ],
              ),
            ),

            const SizedBox(height: BallotSpace.gutterLg),

            // Submit & Auto-Dispatch to HQ
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.onSurface,
                      side: BorderSide(color: c.surfaceBorder),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BallotRadius.xl)),
                      padding: const EdgeInsets.symmetric(vertical: BallotSpace.gutterMd),
                    ),
                    child: const Text('Cancel', style: TextStyle(fontSize: 11)),
                  ),
                ),
                const SizedBox(width: BallotSpace.gutterSm),
                Expanded(
                  flex: 2,
                  child: BallotPrimaryButton(
                    onPressed: _submitIncident,
                    child: const Text('Dispatch to HQ'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color get c => ballotColorsOf(context);

  Widget _severityButton(String label, IncidentSeverity value, Color bgColor, Color textColor, Color? borderColor) {
    final isSelected = _selectedSeverity == value;
    return GestureDetector(
      onTap: () => setState(() => _selectedSeverity = value),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: BallotSpace.gutterSm),
        decoration: BoxDecoration(
          color: isSelected ? bgColor : c.surfaceContainerLow,
          borderRadius: BorderRadius.circular(BallotRadius.sm),
          border: borderColor != null
              ? Border.all(color: isSelected ? borderColor : c.surfaceBorder, width: 1)
              : null,
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: isSelected ? textColor : c.onSurfaceVariant,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
