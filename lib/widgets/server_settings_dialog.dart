import 'package:flutter/material.dart';
import '../services/self_hosted_sync_service.dart';
import '../theme/app_theme.dart';

class ServerSettingsDialog extends StatefulWidget {
  const ServerSettingsDialog({super.key});

  @override
  State<ServerSettingsDialog> createState() => _ServerSettingsDialogState();
}

class _ServerSettingsDialogState extends State<ServerSettingsDialog> {
  late final TextEditingController _apiCtrl;
  late final TextEditingController _lkCtrl;
  bool _testing = false;
  String? _statusMsg;
  bool _statusOk = false;

  @override
  void initState() {
    super.initState();
    _apiCtrl = TextEditingController(text: SelfHostedSyncService.baseUrl);
    _lkCtrl = TextEditingController(text: SelfHostedSyncService.liveKitUrlOverride ?? '');
  }

  @override
  void dispose() {
    _apiCtrl.dispose();
    _lkCtrl.dispose();
    super.dispose();
  }

  Future<void> _test() async {
    setState(() {
      _testing = true;
      _statusMsg = null;
    });
    final ok = await SelfHostedSyncService.instance.testConnection(_apiCtrl.text);
    if (!mounted) return;
    setState(() {
      _testing = false;
      _statusOk = ok;
      _statusMsg = ok
          ? 'Connected to backend (/health OK).'
          : 'Could not reach server. Check URL and firewall.';
    });
  }

  Future<void> _save() async {
    final api = _apiCtrl.text.trim();
    if (api.isEmpty || (!api.startsWith('http://') && !api.startsWith('https://'))) {
      setState(() {
        _statusOk = false;
        _statusMsg = 'API URL must start with http:// or https://';
      });
      return;
    }

    await SelfHostedSyncService.instance.updateServerConfig(
      apiUrl: api,
      liveKitUrl: _lkCtrl.text.trim(),
    );
    if (mounted) {
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Server URL updated to ${SelfHostedSyncService.baseUrl}'),
          backgroundColor: AppTheme.primary,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppTheme.surface,
      title: const Row(
        children: [
          Icon(Icons.dns_outlined, color: AppTheme.accentCyan, size: 20),
          SizedBox(width: 8),
          Text('Server & LiveKit Config', style: TextStyle(fontSize: 16)),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Change server addresses anytime without rebuilding the app.',
              style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _apiCtrl,
              decoration: const InputDecoration(
                labelText: 'FastAPI Server URL',
                hintText: 'https://api.yourdomain.com',
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                ActionChip(
                  label: const Text('Emulator', style: TextStyle(fontSize: 10)),
                  onPressed: () => _apiCtrl.text = 'http://10.0.2.2:8000',
                ),
                ActionChip(
                  label: const Text('Localhost', style: TextStyle(fontSize: 10)),
                  onPressed: () => _apiCtrl.text = 'http://localhost:8000',
                ),
                ActionChip(
                  label: const Text('Current Host', style: TextStyle(fontSize: 10)),
                  onPressed: () {
                    final host = Uri.base.host.isNotEmpty ? Uri.base.host : 'localhost';
                    _apiCtrl.text = 'http://$host:8000';
                  },
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _lkCtrl,
              decoration: const InputDecoration(
                labelText: 'LiveKit URL Override (Optional)',
                hintText: 'ws://<server-host>:7880 or wss://livekit...',
              ),
            ),
            const SizedBox(height: 10),
            if (_statusMsg != null)
              Text(
                _statusMsg!,
                style: TextStyle(
                  color: _statusOk ? AppTheme.primaryLight : AppTheme.danger,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _testing ? null : _test,
          child: Text(
            _testing ? 'Testing...' : 'Test /health',
            style: const TextStyle(color: AppTheme.accentCyan),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel', style: TextStyle(color: AppTheme.textMuted)),
        ),
        ElevatedButton(
          onPressed: _save,
          child: const Text('SAVE'),
        ),
      ],
    );
  }
}
