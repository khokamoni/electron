import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/communication_service.dart';
import '../services/hardware_access_service.dart';
import '../services/security_service.dart';
import '../models/incident_report.dart';
import '../theme/app_theme.dart';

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
    _stationController = TextEditingController(text: widget.initialStation ?? 'Central Polling Booth #42');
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
    final description = _descriptionController.text.trim();
    if (title.isEmpty) return;

    final hardware = context.read<HardwareAccessService>();
    final sec = context.read<SecurityService>();
    final comms = context.read<CommunicationService>();
    final loc = hardware.currentLocation;
    final now = DateTime.now();

    final activeUser = sec.currentUser ?? comms.activeUser;

    final hash = sec.generateEvidenceHash(
      rawContent: '$title|$description',
      stationId: _stationController.text.trim(),
      agentId: activeUser.id,
      timestamp: now,
    );

    final incident = IncidentReport(
      id: 'INC-${now.millisecondsSinceEpoch.toString().substring(7)}',
      title: title,
      category: _selectedCategory,
      severity: _selectedSeverity,
      description: description,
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
      text: '⚠️ URGENT INCIDENT FILED [${_selectedSeverity.name.toUpperCase()}]: $title at ${_stationController.text}. Desc: $description',
    );

    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('✅ Incident recorded and dispatched to Central Legal Command.'),
        backgroundColor: AppTheme.primary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppTheme.surface,
      title: const Row(
        children: [
          Icon(Icons.report_problem, color: AppTheme.warning),
          SizedBox(width: 8),
          Text('Log Election Incident', style: TextStyle(fontSize: 16)),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Incident Title',
                hintText: 'e.g. Unauthorized party agents inside booth',
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _stationController,
              decoration: const InputDecoration(
                labelText: 'Polling Unit / Location',
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            const Text('Category', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
            const SizedBox(height: 4),
            DropdownButtonFormField<IncidentCategory>(
              value: _selectedCategory,
              dropdownColor: AppTheme.surfaceElevated,
              decoration: const InputDecoration(isDense: true),
              items: const [
                DropdownMenuItem(value: IncidentCategory.voterIntimidation, child: Text('Voter Intimidation / Coercion', style: TextStyle(fontSize: 12))),
                DropdownMenuItem(value: IncidentCategory.ballotTampering, child: Text('Ballot Box Tampering / Broken Seals', style: TextStyle(fontSize: 12))),
                DropdownMenuItem(value: IncidentCategory.votingMachineFailure, child: Text('Voting Machine / EVM Failure', style: TextStyle(fontSize: 12))),
                DropdownMenuItem(value: IncidentCategory.boothCapturing, child: Text('Booth Infiltration / Blockade', style: TextStyle(fontSize: 12))),
                DropdownMenuItem(value: IncidentCategory.unauthorizedPollingOfficial, child: Text('Unauthorized Personnel Present', style: TextStyle(fontSize: 12))),
                DropdownMenuItem(value: IncidentCategory.countingIrregularity, child: Text('Counting / Result Sheet Discrepancy', style: TextStyle(fontSize: 12))),
              ],
              onChanged: (val) {
                if (val != null) setState(() => _selectedCategory = val);
              },
            ),
            const SizedBox(height: 12),
            const Text('Severity Level', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
            const SizedBox(height: 4),
            DropdownButtonFormField<IncidentSeverity>(
              value: _selectedSeverity,
              dropdownColor: AppTheme.surfaceElevated,
              decoration: const InputDecoration(isDense: true),
              items: const [
                DropdownMenuItem(value: IncidentSeverity.low, child: Text('Low - Logged for record', style: TextStyle(fontSize: 12))),
                DropdownMenuItem(value: IncidentSeverity.medium, child: Text('Medium - Monitor closely', style: TextStyle(fontSize: 12))),
                DropdownMenuItem(value: IncidentSeverity.high, child: Text('High - Rapid team requested', style: TextStyle(fontSize: 12))),
                DropdownMenuItem(value: IncidentSeverity.critical, child: Text('Critical - Immediate Legal Injunction', style: TextStyle(fontSize: 12, color: AppTheme.danger))),
              ],
              onChanged: (val) {
                if (val != null) setState(() => _selectedSeverity = val);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descriptionController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Detailed Description',
                hintText: 'Include vehicle plates, badge numbers, witness notes...',
                isDense: true,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          child: const Text('Cancel', style: TextStyle(color: AppTheme.textMuted)),
          onPressed: () => Navigator.pop(context),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.warning),
          onPressed: _submitIncident,
          child: const Text('Submit & Dispatch', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }
}
