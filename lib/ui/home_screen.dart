import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../config/device_profile.dart';
import '../data/button_store.dart';
import '../models/scene_button.dart';
import '../services/error_text.dart';
import '../services/power/power_controller.dart';
import '../services/scene_runner.dart';
import '../services/tuya/tuya_service.dart';
import '../services/update_service.dart';
import 'big_button.dart';
import 'confirm_dialog.dart';
import 'settings_screen.dart';
import 'update_dialog.dart';

/// Full-screen grid of 8 big buttons.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.profile,
    required this.store,
    required this.runner,
    required this.service,
    required this.power,
    this.updater,
  });

  final DeviceProfile profile;
  final ButtonStore store;
  final SceneRunner runner;
  final TuyaService service;
  final PowerController power;
  final UpdateService? updater;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  List<SceneButton>? _buttons;
  final Map<int, RunState> _states = {};
  Timer? _clock;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    widget.store.load().then((b) => setState(() => _buttons = b));
    WidgetsBinding.instance.addObserver(this);
    _startClock();
    widget.power.addListener(_onPower);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkUpdate());
  }

  void _onPower() {
    if (mounted) setState(() {});
  }

  /// Updates the clock once per minute, at the minute change.
  /// One timer at a time, and none in the background.
  void _startClock() {
    _clock?.cancel();
    final now = DateTime.now();
    if (now.minute != _now.minute || now.hour != _now.hour) setState(() => _now = now);
    final wait = Duration(seconds: 60 - now.second, milliseconds: -now.millisecond);
    _clock = Timer(wait, _startClock);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startClock();
    } else {
      _clock?.cancel();
    }
  }

  /// Checks for a new version at start. Errors are ignored (no internet).
  Future<void> _checkUpdate() async {
    final updater = widget.updater;
    // Battery saver: no network check at start. Settings can still check.
    if (updater == null || widget.power.saving) return;
    try {
      final info = await updater.check();
      if (info != null && mounted) await showUpdateDialog(context, updater, info);
    } catch (_) {}
  }

  @override
  void dispose() {
    _clock?.cancel();
    widget.power.removeListener(_onPower);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _snack(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 4)));

  Future<void> _run(SceneButton b) async {
    if (widget.runner.requiresLink && !b.isLinked) {
      _snack(describeError(const NoSceneLinked()));
      return;
    }
    if (!await confirmRun(context, b) || !mounted) return;
    setState(() => _states[b.id] = RunState.running);
    var hold = const Duration(milliseconds: 1500);
    try {
      await widget.runner.run(b);
      if (!mounted) return;
      setState(() => _states[b.id] = RunState.done);
    } catch (e) {
      if (!mounted) return;
      setState(() => _states[b.id] = RunState.error);
      _snack(describeError(e));
      hold = const Duration(seconds: 3);
    }
    await Future.delayed(hold);
    if (mounted) setState(() => _states[b.id] = RunState.idle);
  }

  Future<void> _openSettings() async {
    final result = await Navigator.of(context).push<List<SceneButton>>(
      MaterialPageRoute(builder: (_) => SettingsScreen(
        buttons: _buttons!,
        service: widget.service,
        store: widget.store,
        power: widget.power,
        updater: widget.updater,
      )),
    );
    if (result != null) {
      setState(() => _buttons = result);
      await widget.store.save(result);
    } else {
      // Back without Save: reload, because an import saves directly.
      final stored = await widget.store.load();
      if (mounted) setState(() => _buttons = stored);
    }
  }

  @override
  Widget build(BuildContext context) {
    final buttons = _buttons;
    return Scaffold(
      body: SafeArea(
        child: buttons == null
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  _TopBar(
                    title: 'Gundil Tap To Run',
                    subtitle: widget.profile.label,
                    now: _now,
                    saving: widget.power.saving,
                    onSettings: _openSettings,
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                      child: LayoutBuilder(builder: (context, c) {
                        final (cols, rows) = widget.profile.gridFor(c.maxWidth, c.maxHeight);
                        const gap = 12.0;
                        final w = (c.maxWidth - gap * (cols - 1)) / cols;
                        final h = (c.maxHeight - gap * (rows - 1)) / rows;
                        return Wrap(
                          spacing: gap,
                          runSpacing: gap,
                          children: [
                            for (final b in buttons)
                              SizedBox(
                                width: w,
                                height: h,
                                child: BigButton(
                                  button: b,
                                  state: _states[b.id] ?? RunState.idle,
                                  highContrast: widget.profile.highContrast,
                                  showUnlinked: widget.runner.requiresLink && !b.isLinked,
                                  haptics: !widget.power.saving,
                                  onTap: () => _run(b),
                                ),
                              ),
                          ],
                        );
                      }),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.title,
    required this.subtitle,
    required this.now,
    required this.saving,
    required this.onSettings,
  });

  final String title;
  final String subtitle;
  final DateTime now;
  final bool saving;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final time = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    const dim = TextStyle(color: Colors.white54, fontSize: 14);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Image.asset('assets/branding/logo.png', width: 28, height: 28),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(
                  text: title,
                  style: const TextStyle(color: Colors.white70, fontSize: 16, fontWeight: FontWeight.w600),
                ),
                TextSpan(text: '  ·  $subtitle', style: dim),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (saving)
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Tooltip(
                message: 'Battery saver is on',
                child: Icon(Icons.energy_savings_leaf, key: ValueKey('saver_icon'), size: 18, color: Colors.lightGreenAccent),
              ),
            ),
          Text(time, style: const TextStyle(color: Colors.white70, fontSize: 16, fontWeight: FontWeight.w600)),
          // Long-press opens settings. A tap only shows a hint.
          // This stops accidental taps while driving.
          IconButton(
            key: const ValueKey('settings'),
            icon: const Icon(Icons.settings, color: Colors.white38),
            onLongPress: onSettings,
            onPressed: () => ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(const SnackBar(
                content: Text('Long-press the gear to open settings'),
                duration: Duration(seconds: 2),
              )),
          ),
        ],
      ),
    );
  }
}
