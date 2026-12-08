import 'package:material_ui/material_ui.dart';

import '../models/scene_button.dart';

/// Edit label, icon and color of the 8 buttons.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.buttons});

  final List<SceneButton> buttons;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late List<SceneButton> _buttons = List.of(widget.buttons);

  Future<void> _edit(int index) async {
    final edited = await showDialog<SceneButton>(
      context: context,
      builder: (_) => _EditDialog(button: _buttons[index]),
    );
    if (edited != null) setState(() => _buttons[index] = edited);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        actions: [
          TextButton(
            onPressed: () => setState(() => _buttons = SceneButton.defaults()),
            child: const Text('Reset'),
          ),
          FilledButton(
            key: const ValueKey('save'),
            onPressed: () => Navigator.of(context).pop(_buttons),
            child: const Text('Save'),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const _SectionTitle('Buttons'),
          for (var i = 0; i < _buttons.length; i++)
            Card(
              child: ListTile(
                key: ValueKey('edit_$i'),
                leading: CircleAvatar(
                  backgroundColor: _buttons[i].color,
                  foregroundColor: Colors.white,
                  child: Icon(_buttons[i].icon),
                ),
                title: Text(_buttons[i].label),
                subtitle: Text(_buttons[i].sceneId.isEmpty
                    ? 'No scene linked'
                    : 'Scene ${_buttons[i].sceneId}'),
                trailing: const Icon(Icons.edit),
                onTap: () => _edit(i),
              ),
            ),
          const SizedBox(height: 24),
          const _SectionTitle('Tuya Cloud account'),
          const Card(
            child: ListTile(
              enabled: false,
              leading: Icon(Icons.cloud_outlined),
              title: Text('Link SmartLife account'),
              subtitle: Text('Coming in v0.3.0: Access ID, Secret, region, scene list.'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      );
}

class _EditDialog extends StatefulWidget {
  const _EditDialog({required this.button});
  final SceneButton button;

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late final _label = TextEditingController(text: widget.button.label);
  late String _icon = widget.button.iconKey;
  late Color _color = widget.button.color;

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Edit button ${widget.button.id + 1}'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const ValueKey('label'),
                controller: _label,
                maxLength: 24,
                decoration: const InputDecoration(labelText: 'Label'),
              ),
              const SizedBox(height: 8),
              const Text('Icon'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final e in kSceneIcons.entries)
                    ChoiceChip(
                      label: Icon(e.value, size: 22),
                      selected: _icon == e.key,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _icon = e.key),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              const Text('Color'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in kSceneColors)
                    GestureDetector(
                      onTap: () => setState(() => _color = c),
                      child: CircleAvatar(
                        radius: 18,
                        backgroundColor: c,
                        child: _color == c ? const Icon(Icons.check, color: Colors.white) : null,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          key: const ValueKey('ok'),
          onPressed: () => Navigator.pop(
            context,
            widget.button.copyWith(
              label: _label.text.trim().isEmpty ? widget.button.label : _label.text.trim(),
              iconKey: _icon,
              color: _color,
            ),
          ),
          child: const Text('OK'),
        ),
      ],
    );
  }
}
