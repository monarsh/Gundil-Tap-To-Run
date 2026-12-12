import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../data/button_store.dart';
import '../data/scene_cache.dart';

import '../models/scene_button.dart';
import '../models/tuya_scene.dart';
import '../services/error_text.dart';
import '../services/power/power_controller.dart';
import '../services/power/power_settings.dart';
import '../services/settings_backup.dart';
import '../services/tuya/tuya_credentials.dart';
import '../services/tuya/tuya_region.dart';
import '../services/tuya/tuya_service.dart';
import '../services/update_service.dart';
import 'update_dialog.dart';

/// Tuya account, power, backup, and label, icon, color and scene of each button.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.buttons,
    required this.service,
    required this.store,
    required this.power,
    this.updater,
  });

  final List<SceneButton> buttons;
  final TuyaService service;
  final ButtonStore store;
  final PowerController power;
  final UpdateService? updater;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late List<SceneButton> _buttons = List.of(widget.buttons);

  final _accessId = TextEditingController();
  final _secret = TextEditingController();
  final _homeId = TextEditingController();
  TuyaRegion _region = TuyaRegion.centralEurope;
  bool _showSecret = false;

  bool _busy = false;
  String? _status;
  bool _statusOk = false;

  /// Scene list for the picker. Shown from the cache first, then refreshed.
  final _scenes = ValueNotifier<List<TuyaScene>>(const []);
  final _scenesLoading = ValueNotifier<bool>(false);
  final _sceneCache = SceneCache();

  String _version = '';
  bool _checking = false;
  String? _updateStatus;
  bool _prerelease = true;

  @override
  void initState() {
    super.initState();
    widget.service.credentials().then((c) {
      if (!mounted) return;
      setState(() {
        _region = c.region;
        _accessId.text = c.accessId;
        _secret.text = c.accessSecret;
        _homeId.text = c.homeId;
      });
      _initScenes(c.isComplete);
    });
    widget.updater?.currentVersion().then((v) {
      if (mounted) setState(() => _version = v);
    });
    widget.updater?.includePrereleases().then((v) {
      if (mounted) setState(() => _prerelease = v);
    });
  }

  void _snack(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  /// Saves all settings to a JSON file the user picks.
  Future<void> _export() async {
    final withSecret = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Export settings'),
        content: const Text(
          'The file can include your Tuya Access Secret. '
          'Anyone with that file can run your scenes. Keep it private.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const ValueKey('export_no_secret'),
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Without secret'),
          ),
          FilledButton(
            key: const ValueKey('export_with_secret'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('With secret'),
          ),
        ],
      ),
    );
    if (withSecret == null) return;
    try {
      final text = SettingsBackup(
        credentials: _form,
        buttons: _buttons,
        power: widget.power.settings,
      ).encode(includeSecret: withSecret, appVersion: _version);
      final uri = await FilePicker.saveFile(
        fileName: SettingsBackup.fileName(),
        bytes: utf8.encode(text),
        mimeType: 'application/json',
      );
      if (uri != null && mounted) _snack('Settings exported.');
    } catch (e) {
      if (mounted) _snack('Export failed: $e');
    }
  }

  /// Reads a JSON file and replaces all settings.
  Future<void> _import() async {
    try {
      final files = await FilePicker.pickFiles();
      if (files.isEmpty || !mounted) return;
      final text = utf8.decode(await files.first.readAsBytes());
      final backup = SettingsBackup.decode(
        text,
        currentSecret: _secret.text.trim(),
        deviceType: widget.power.deviceType,
      );
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Import settings?'),
          content: const Text(
            'This replaces the Tuya account, power settings and all buttons.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const ValueKey('import_confirm'),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Import'),
            ),
          ],
        ),
      );
      if (ok != true) return;
      await widget.service.update(backup.credentials);
      await widget.store.save(backup.buttons);
      if (backup.power != null) await widget.power.update(backup.power!);
      if (!mounted) return;
      setState(() {
        _buttons = List.of(backup.buttons);
        _region = backup.credentials.region;
        _accessId.text = backup.credentials.accessId;
        _secret.text = backup.credentials.accessSecret;
        _homeId.text = backup.credentials.homeId;
        _status = null;
      });
      _snack('Settings imported.');
    } on FormatException catch (e) {
      if (mounted) _snack(e.message);
    } catch (e) {
      if (mounted) _snack('Import failed: $e');
    }
  }

  Future<void> _checkUpdate() async {
    final updater = widget.updater;
    if (updater == null) return;
    setState(() {
      _checking = true;
      _updateStatus = null;
    });
    try {
      final info = await updater.check();
      if (!mounted) return;
      if (info == null) {
        setState(() => _updateStatus = 'You have the latest version.');
      } else {
        await showUpdateDialog(context, updater, info);
      }
    } catch (e) {
      if (mounted) setState(() => _updateStatus = 'Check failed: $e');
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  /// Shows cached scenes, then refreshes them in the background.
  Future<void> _initScenes(bool canRefresh) async {
    final cached = await _sceneCache.load();
    if (!mounted) return;
    if (cached.isNotEmpty) _scenes.value = cached;
    // Fewer network calls: refresh only a missing or old list. "Load scenes" always refreshes.
    if (!canRefresh || (cached.isNotEmpty && !await _sceneCache.isStale())) return;
    if (!mounted) return;
    _scenesLoading.value = true;
    try {
      final fresh = await (await widget.service.client()).listAllScenes();
      if (!mounted) return;
      _scenes.value = fresh;
      await _sceneCache.save(fresh);
    } catch (_) {
      // Keep the cached list. "Load scenes" shows the error.
    } finally {
      if (mounted) _scenesLoading.value = false;
    }
  }

  @override
  void dispose() {
    _scenes.dispose();
    _scenesLoading.dispose();
    _accessId.dispose();
    _secret.dispose();
    _homeId.dispose();
    super.dispose();
  }

  TuyaCredentials get _form => TuyaCredentials(
    region: _region,
    accessId: _accessId.text.trim(),
    accessSecret: _secret.text.trim(),
    homeId: _homeId.text.trim(),
  );

  Future<void> _withBusy(Future<String> Function() action) async {
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      await widget.service.update(_form);
      final msg = await action();
      if (mounted) setState(() => _setStatus(msg, true));
    } catch (e) {
      if (mounted) setState(() => _setStatus(describeError(e), false));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _setStatus(String text, bool ok) {
    _status = text;
    _statusOk = ok;
  }

  Future<void> _test() => _withBusy(() async {
    await (await widget.service.client()).testConnection();
    return 'Connection OK.';
  });

  Future<void> _loadScenes() => _withBusy(() async {
    final scenes = await (await widget.service.client()).listAllScenes();
    _scenes.value = scenes;
    await _sceneCache.save(scenes);
    return scenes.isEmpty
        ? 'No Tap-to-Run scenes found.'
        : '${scenes.length} scenes loaded. Tap a button below to link a scene.';
  });

  Future<void> _save() async {
    await widget.service.update(_form);
    if (mounted) Navigator.of(context).pop(_buttons);
  }

  Future<void> _edit(int index) async {
    final edited = await showDialog<SceneButton>(
      context: context,
      builder: (_) => _EditDialog(
        button: _buttons[index],
        scenes: _scenes,
        loading: _scenesLoading,
      ),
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
            child: const Text('Reset buttons'),
          ),
          FilledButton(
            key: const ValueKey('save'),
            onPressed: _save,
            child: const Text('Save'),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const _SectionTitle('Tuya Cloud account'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<TuyaRegion>(
                    key: const ValueKey('region'),
                    initialValue: _region,
                    decoration: const InputDecoration(labelText: 'Data center'),
                    items: [
                      for (final r in TuyaRegion.values)
                        DropdownMenuItem(value: r, child: Text(r.label)),
                    ],
                    onChanged: (r) => setState(() => _region = r ?? _region),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const ValueKey('access_id'),
                    controller: _accessId,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'Access ID (Client ID)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const ValueKey('access_secret'),
                    controller: _secret,
                    autocorrect: false,
                    obscureText: !_showSecret,
                    decoration: InputDecoration(
                      labelText: 'Access Secret (Client Secret)',
                      suffixIcon: IconButton(
                        icon: Icon(
                          _showSecret ? Icons.visibility_off : Icons.visibility,
                        ),
                        onPressed: () =>
                            setState(() => _showSecret = !_showSecret),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const ValueKey('home_id'),
                    controller: _homeId,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'Home ID (optional)',
                      helperText: 'Leave empty to find homes from the linked SmartLife account.',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        key: const ValueKey('test'),
                        onPressed: _busy ? null : _test,
                        icon: const Icon(Icons.wifi_tethering),
                        label: const Text('Test connection'),
                      ),
                      FilledButton.icon(
                        key: const ValueKey('load_scenes'),
                        onPressed: _busy ? null : _loadScenes,
                        icon: const Icon(Icons.download),
                        label: const Text('Load scenes'),
                      ),
                      if (_busy)
                        const Padding(
                          padding: EdgeInsets.all(8),
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(),
                          ),
                        ),
                    ],
                  ),
                  if (_status != null) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          _statusOk ? Icons.check_circle : Icons.error,
                          color: _statusOk ? Colors.green : Colors.redAccent,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(_status!, key: const ValueKey('status')),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const _HelpCard(),
          const SizedBox(height: 24),
          if (widget.updater != null) ...[
            const _SectionTitle('App'),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.system_update),
                    title: Text('Version $_version'),
                    subtitle: Text(
                      _updateStatus ?? 'Updates come from GitHub Releases.',
                    ),
                    trailing: _checking
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(),
                          )
                        : FilledButton.tonal(
                            key: const ValueKey('check_update'),
                            onPressed: _checkUpdate,
                            child: const Text('Check for update'),
                          ),
                  ),
                  SwitchListTile(
                    key: const ValueKey('prerelease'),
                    secondary: const Icon(Icons.science_outlined),
                    title: const Text('Get pre-releases'),
                    subtitle: const Text(
                      'On: test versions too. Off: production versions only.',
                    ),
                    value: _prerelease,
                    onChanged: (v) {
                      setState(() => _prerelease = v);
                      widget.updater?.setIncludePrereleases(v);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
          const _SectionTitle('Power'),
          _PowerCard(power: widget.power),
          const SizedBox(height: 24),
          const _SectionTitle('Backup'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    key: const ValueKey('export'),
                    onPressed: _export,
                    icon: const Icon(Icons.upload_file),
                    label: const Text('Export settings'),
                  ),
                  OutlinedButton.icon(
                    key: const ValueKey('import'),
                    onPressed: _import,
                    icon: const Icon(Icons.file_open),
                    label: const Text('Import settings'),
                  ),
                  const Text('Tuya account, power settings and all buttons, as a JSON file.'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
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
                subtitle: Text(
                  _buttons[i].isLinked
                      ? 'Scene: ${_buttons[i].sceneName}'
                      : 'No scene linked',
                ),
                trailing: Icon(
                  _buttons[i].isLinked ? Icons.link : Icons.link_off,
                ),
                onTap: () => _edit(i),
              ),
            ),
        ],
      ),
    );
  }
}

class _HelpCard extends StatelessWidget {
  const _HelpCard();

  @override
  Widget build(BuildContext context) => const Card(
    child: ExpansionTile(
      leading: Icon(Icons.help_outline),
      title: Text('How to get Access ID and Secret'),
      childrenPadding: EdgeInsets.fromLTRB(16, 0, 16, 16),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '1. Sign in at platform.tuya.com.\n'
          '2. Cloud > Development > Create Cloud Project. Industry: Smart Home. '
          'Data center: the same as your SmartLife account.\n'
          '3. Open the project > Devices > Link App Account > Add App Account. '
          'Scan the QR code with the SmartLife app (Me > scan icon).\n'
          '4. Overview tab: copy Access ID/Client ID and Access Secret/Client Secret.\n'
          '5. Service API: make sure IoT Core is active. Renew the free trial when it ends.\n'
          '6. Enter the values here. Tap Test connection, then Load scenes.',
        ),
      ],
    ),
  );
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
  const _EditDialog({
    required this.button,
    required this.scenes,
    required this.loading,
  });
  final SceneButton button;
  final ValueListenable<List<TuyaScene>> scenes;
  final ValueListenable<bool> loading;

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late final _label = TextEditingController(text: widget.button.label);
  late String _icon = widget.button.iconKey;
  late Color _color = widget.button.color;

  /// Selected scene id. Empty = no scene.
  late String _sceneId = widget.button.sceneId;

  /// Loaded scenes, plus the linked scene when it is not in the loaded list.
  List<TuyaScene> get _options {
    final scenes = widget.scenes.value;
    return [
      ...scenes,
      if (widget.button.isLinked &&
          !scenes.any((s) => s.id == widget.button.sceneId))
        TuyaScene(
          id: widget.button.sceneId,
          name: widget.button.sceneName,
          homeId: widget.button.homeId,
          api: widget.button.sceneApi,
        ),
    ];
  }

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  SceneButton _result() {
    final label = _label.text.trim().isEmpty
        ? widget.button.label
        : _label.text.trim();
    final scene = _options.where((s) => s.id == _sceneId).firstOrNull;
    return widget.button
        .copyWith(label: label, iconKey: _icon, color: _color)
        .withScene(scene);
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
              ListenableBuilder(
                listenable: Listenable.merge([widget.scenes, widget.loading]),
                builder: (context, _) {
                  final options = _options;
                  final loading = widget.loading.value;
                  return DropdownButtonFormField<String>(
                    key: const ValueKey('scene'),
                    initialValue: _sceneId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'SmartLife scene',
                      suffixIcon: loading
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : null,
                      helperText: loading
                          ? 'Loading scenes…'
                          : widget.scenes.value.isEmpty
                          ? 'No scenes. Check the Tuya account, then tap "Load scenes".'
                          : null,
                    ),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('None')),
                      for (final s in options)
                        DropdownMenuItem(
                          value: s.id,
                          child: Text(s.name, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => setState(() => _sceneId = v ?? ''),
                  );
                },
              ),
              const SizedBox(height: 16),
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
                        child: _color == c
                            ? const Icon(Icons.check, color: Colors.white)
                            : null,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('ok'),
          onPressed: () => Navigator.pop(context, _result()),
          child: const Text('OK'),
        ),
      ],
    );
  }
}


/// Keep screen on, dim when idle, battery saver.
class _PowerCard extends StatelessWidget {
  const _PowerCard({required this.power});

  final PowerController power;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: power,
      builder: (context, _) {
        final s = power.settings;
        final st = power.state;
        final status = [
          st.charging ? 'Charging' : 'On battery',
          if (st.systemSaver) 'Android battery saver on',
          power.keepOn ? 'Screen stays on' : 'Screen uses system timeout',
          if (power.released) 'Idle on battery',
          if (power.saving) 'App battery saver active',
        ].join(' · ');
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(power.saving ? Icons.energy_savings_leaf : Icons.battery_std,
                        color: power.saving ? Colors.lightGreenAccent : null),
                    const SizedBox(width: 8),
                    Expanded(child: Text(status, key: const ValueKey('power_status'))),
                  ],
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<KeepScreenOn>(
                  key: const ValueKey('keep_screen_on'),
                  initialValue: s.keepScreenOn,
                  decoration: const InputDecoration(labelText: 'Keep screen on'),
                  items: [
                    for (final v in KeepScreenOn.values) DropdownMenuItem(value: v, child: Text(v.label)),
                  ],
                  onChanged: (v) => power.update(s.copyWith(keepScreenOn: v)),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  key: const ValueKey('dim_after'),
                  initialValue: kDimChoices.contains(s.dimAfterSeconds) ? s.dimAfterSeconds : 0,
                  decoration: const InputDecoration(
                    labelText: 'Dim screen when idle',
                    helperText: 'Only while the app keeps the screen on. First touch wakes the screen.',
                  ),
                  items: [
                    for (final v in kDimChoices) DropdownMenuItem(value: v, child: Text(dimLabel(v))),
                  ],
                  onChanged: (v) => power.update(s.copyWith(dimAfterSeconds: v)),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  key: const ValueKey('screen_off_after'),
                  initialValue:
                      kScreenOffChoices.contains(s.screenOffAfterSeconds) ? s.screenOffAfterSeconds : 0,
                  decoration: const InputDecoration(
                    labelText: 'Screen off on battery after',
                    helperText: 'On battery, the app stops holding the screen on after this idle time. '
                        'Android then turns the screen off.',
                    helperMaxLines: 3,
                  ),
                  items: [
                    for (final v in kScreenOffChoices) DropdownMenuItem(value: v, child: Text(dimLabel(v))),
                  ],
                  onChanged: (v) => power.update(s.copyWith(screenOffAfterSeconds: v)),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<BatterySaver>(
                  key: const ValueKey('battery_saver'),
                  initialValue: s.saver,
                  decoration: const InputDecoration(
                    labelText: 'Battery saver',
                    helperText: 'Saver: screen-on only on a charger, faster dimming, black theme, '
                        'no vibration or animation, no update check at start.',
                    helperMaxLines: 3,
                  ),
                  items: [
                    for (final v in BatterySaver.values) DropdownMenuItem(value: v, child: Text(v.label)),
                  ],
                  onChanged: (v) => power.update(s.copyWith(saver: v)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
