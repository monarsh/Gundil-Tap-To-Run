import 'package:material_ui/material_ui.dart';

/// Icons the user can pick. Keys are stored, so the set must stay stable.
const Map<String, IconData> kSceneIcons = {
  'light': Icons.lightbulb,
  'light_off': Icons.lightbulb_outline,
  'power': Icons.power_settings_new,
  'door': Icons.door_front_door,
  'garage': Icons.garage,
  'gate': Icons.fence,
  'lock': Icons.lock,
  'unlock': Icons.lock_open,
  'fan': Icons.air,
  'ac': Icons.ac_unit,
  'heat': Icons.local_fire_department,
  'tv': Icons.tv,
  'music': Icons.music_note,
  'curtain': Icons.curtains,
  'home': Icons.home,
  'away': Icons.directions_car,
  'night': Icons.bedtime,
  'sun': Icons.wb_sunny,
  'water': Icons.water_drop,
  'plug': Icons.power,
  'camera': Icons.videocam,
  'alarm': Icons.notifications_active,
  'party': Icons.celebration,
  'star': Icons.star,
};

/// Colors the user can pick.
const List<Color> kSceneColors = [
  Color(0xFF1E88E5),
  Color(0xFF43A047),
  Color(0xFFFB8C00),
  Color(0xFFE53935),
  Color(0xFF8E24AA),
  Color(0xFF00ACC1),
  Color(0xFFFDD835),
  Color(0xFF6D4C41),
  Color(0xFF3949AB),
  Color(0xFFD81B60),
  Color(0xFF00897B),
  Color(0xFF546E7A),
];

/// One of the 8 big buttons.
class SceneButton {
  const SceneButton({
    required this.id,
    required this.label,
    required this.iconKey,
    required this.color,
    this.sceneId = '',
  });

  final int id;
  final String label;
  final String iconKey;
  final Color color;

  /// Tuya scene id. Empty until v0.4.0 binds it.
  final String sceneId;

  IconData get icon => kSceneIcons[iconKey] ?? Icons.star;

  SceneButton copyWith({String? label, String? iconKey, Color? color, String? sceneId}) =>
      SceneButton(
        id: id,
        label: label ?? this.label,
        iconKey: iconKey ?? this.iconKey,
        color: color ?? this.color,
        sceneId: sceneId ?? this.sceneId,
      );

  Map<String, Object> toJson() => {
        'id': id,
        'label': label,
        'icon': iconKey,
        'color': color.toARGB32(),
        'sceneId': sceneId,
      };

  factory SceneButton.fromJson(Map<String, dynamic> j) => SceneButton(
        id: j['id'] as int,
        label: j['label'] as String,
        iconKey: j['icon'] as String,
        color: Color(j['color'] as int),
        sceneId: (j['sceneId'] as String?) ?? '',
      );

  static List<SceneButton> defaults() {
    const icons = ['light', 'power', 'door', 'garage', 'ac', 'tv', 'night', 'away'];
    return List.generate(
      8,
      (i) => SceneButton(
        id: i,
        label: 'Scene ${i + 1}',
        iconKey: icons[i],
        color: kSceneColors[i],
      ),
    );
  }
}
