import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/scene_button.dart';

enum RunState { idle, running, done, error }

/// One big full-tile button.
class BigButton extends StatelessWidget {
  const BigButton({
    super.key,
    required this.button,
    required this.state,
    required this.onTap,
    this.highContrast = false,
    this.showUnlinked = false,
    this.haptics = true,
  });

  final SceneButton button;
  final RunState state;
  final VoidCallback onTap;
  final bool highContrast;

  /// Shows a small "no scene" badge.
  final bool showUnlinked;

  /// Vibrate on tap. Off in battery saver mode.
  final bool haptics;

  @override
  Widget build(BuildContext context) {
    final base = state == RunState.error ? const Color(0xFFC62828) : button.color;
    final top = Color.lerp(base, Colors.white, 0.12)!;
    final bottom = Color.lerp(base, Colors.black, highContrast ? 0.35 : 0.2)!;
    final onColor = base.computeLuminance() > 0.5 ? Colors.black87 : Colors.white;

    return LayoutBuilder(builder: (context, c) {
      final side = c.biggest.shortestSide;
      final iconSize = side * 0.38;
      final fontSize = (side * 0.13).clamp(14.0, 40.0);

      return Semantics(
        button: true,
        label: button.label,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          elevation: 4,
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [top, bottom],
              ),
              border: highContrast
                  ? Border.all(color: Colors.white24, width: 2)
                  : null,
              borderRadius: BorderRadius.circular(24),
            ),
            child: InkWell(
              onTap: state == RunState.running
                  ? null
                  : () {
                      if (haptics) HapticFeedback.mediumImpact();
                      onTap();
                    },
              child: Stack(
                children: [
                  if (showUnlinked)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Icon(Icons.link_off, size: 22, color: onColor.withValues(alpha: 0.7)),
                    ),
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            child: _stateIcon(iconSize, onColor),
                          ),
                          SizedBox(height: side * 0.05),
                          Text(
                            button.label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              color: onColor,
                              fontSize: fontSize,
                              fontWeight: FontWeight.w700,
                              height: 1.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _stateIcon(double size, Color color) {
    switch (state) {
      case RunState.running:
        return SizedBox(
          key: const ValueKey('running'),
          width: size,
          height: size,
          child: Padding(
            padding: EdgeInsets.all(size * 0.15),
            child: CircularProgressIndicator(color: color, strokeWidth: size * 0.08),
          ),
        );
      case RunState.done:
        return Icon(Icons.check_circle, key: const ValueKey('done'), size: size, color: color);
      case RunState.error:
        return Icon(Icons.error, key: const ValueKey('error'), size: size, color: color);
      case RunState.idle:
        return Icon(button.icon, key: const ValueKey('idle'), size: size, color: color);
    }
  }
}
