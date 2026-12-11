import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:ota_update/ota_update.dart';

import '../services/update_service.dart';

/// Asks the user to update. On "Update", downloads and installs.
Future<void> showUpdateDialog(BuildContext context, UpdateService service, UpdateInfo info) async {
  final go = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Update to ${info.version}${info.prerelease ? ' (pre-release)' : ''}?'),
      content: SizedBox(
        width: 480,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 320),
          child: SingleChildScrollView(
            child: Text(info.notes.isEmpty ? 'A new version is available.' : info.notes),
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('update_later'),
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Later'),
        ),
        FilledButton(
          key: const ValueKey('update_now'),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Update'),
        ),
      ],
    ),
  );
  if (go != true || !context.mounted) return;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ProgressDialog(service: service, info: info),
  );
}

class _ProgressDialog extends StatefulWidget {
  const _ProgressDialog({required this.service, required this.info});

  final UpdateService service;
  final UpdateInfo info;

  @override
  State<_ProgressDialog> createState() => _ProgressDialogState();
}

class _ProgressDialogState extends State<_ProgressDialog> {
  StreamSubscription<OtaEvent>? _sub;
  double? _progress;
  String _text = 'Downloading…';
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final stream = await widget.service.install(widget.info);
      _sub = stream.listen(_onEvent, onError: (Object e) => _finish('Update failed: $e'));
    } catch (e) {
      _finish('Update failed: $e');
    }
  }

  void _onEvent(OtaEvent e) {
    if (!mounted) return;
    switch (e.status) {
      case OtaStatus.DOWNLOADING:
        setState(() {
          final p = double.tryParse(e.value ?? '');
          _progress = p == null ? null : p / 100;
          _text = 'Downloading… ${e.value ?? ''}%';
        });
      case OtaStatus.INSTALLING:
      case OtaStatus.INSTALLATION_DONE:
        Navigator.of(context).pop();
      case OtaStatus.PERMISSION_NOT_GRANTED_ERROR:
        _finish('Allow "Install unknown apps" for Gundil Tap To Run in Android settings. Then try again.');
      case OtaStatus.CHECKSUM_ERROR:
        _finish('Download is damaged. Try again.');
      case OtaStatus.ALREADY_RUNNING_ERROR:
        _finish('An update is already downloading.');
      case OtaStatus.CANCELED:
        _finish('Update canceled.');
      default:
        _finish('Update failed: ${e.value ?? e.status.name}');
    }
  }

  void _finish(String text) {
    if (!mounted) return;
    setState(() {
      _text = text;
      _done = true;
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Version ${widget.info.version}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!_done) LinearProgressIndicator(value: _progress),
            const SizedBox(height: 12),
            Text(_text),
          ],
        ),
        actions: [
          if (_done) TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        ],
      );
}
