import 'package:material_ui/material_ui.dart';

import '../models/scene_button.dart';

/// Asks the user to confirm before a scene runs.
/// Returns true only when the user taps "Run".
Future<bool> confirmRun(BuildContext context, SceneButton button) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (_) => _ConfirmDialog(button: button),
  );
  return result ?? false;
}

class _ConfirmDialog extends StatelessWidget {
  const _ConfirmDialog({required this.button});

  final SceneButton button;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final width = (size.width * 0.8).clamp(280.0, 560.0);
    final onColor =
        button.color.computeLuminance() > 0.5 ? Colors.black87 : Colors.white;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: SizedBox(
        width: width,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 40,
                backgroundColor: button.color,
                child: Icon(button.icon, size: 44, color: onColor),
              ),
              const SizedBox(height: 16),
              Text(
                'Run "${button.label}"?',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 64,
                      child: OutlinedButton(
                        key: const ValueKey('confirm_cancel'),
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel', style: TextStyle(fontSize: 22)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: SizedBox(
                      height: 64,
                      child: FilledButton(
                        key: const ValueKey('confirm_run'),
                        style: FilledButton.styleFrom(
                          backgroundColor: button.color,
                          foregroundColor: onColor,
                        ),
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Run',
                            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
