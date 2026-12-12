import 'package:material_ui/material_ui.dart';

import 'tuya_scene.dart';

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

/// Number of big buttons on the home screen.
const kButtonCount = 10;

/// One of the big buttons.
class SceneButton {
  const SceneButton({
    required this.id,
    required this.label,
    required this.iconKey,
    required this.color,
    this.sceneId = '',
    this.sceneName = '',
    this.homeId = '',
    this.sceneApi = SceneApi.v2,
  });

  final int id;
  final String label;
  final String iconKey;
  final Color color;

  /// Linked Tuya scene. Empty [sceneId] means no scene is linked.
  final String sceneId;
  final String sceneName;
  final String homeId;
  final SceneApi sceneApi;

  bool get isLinked => sceneId.isNotEmpty;

  IconData get icon => kSceneIcons[iconKey] ?? Icons.star;

  SceneButton copyWith({String? label, String? iconKey, Color? color}) => SceneButton(
        id: id,
        label: label ?? this.label,
        iconKey: iconKey ?? this.iconKey,
        color: color ?? this.color,
        sceneId: sceneId,
        sceneName: sceneName,
        homeId: homeId,
        sceneApi: sceneApi,
      );

  /// Links [scene], or removes the link when [scene] is null.
  SceneButton withScene(TuyaScene? scene) => SceneButton(
        id: id,
        label: label,
        iconKey: iconKey,
        color: color,
        sceneId: scene?.id ?? '',
        sceneName: scene?.name ?? '',
        homeId: scene?.homeId ?? '',
        sceneApi: scene?.api ?? SceneApi.v2,
      );

  Map<String, Object> toJson() => {
        'id': id,
        'label': label,
        'icon': iconKey,
        'color': color.toARGB32(),
        'sceneId': sceneId,
        'sceneName': sceneName,
        'homeId': homeId,
        'sceneApi': sceneApi.name,
      };

  factory SceneButton.fromJson(Map<String, dynamic> j) => SceneButton(
        id: j['id'] as int,
        label: j['label'] as String,
        iconKey: j['icon'] as String,
        color: Color(j['color'] as int),
        sceneId: (j['sceneId'] as String?) ?? '',
        sceneName: (j['sceneName'] as String?) ?? '',
        homeId: (j['homeId'] as String?) ?? '',
        sceneApi: j['sceneApi'] == 'legacy' ? SceneApi.legacy : SceneApi.v2,
      );

  static List<SceneButton> defaults() {
    const icons = ['light', 'power', 'door', 'garage', 'ac', 'tv', 'night', 'away', 'plug', 'camera'];
    return List.generate(
      kButtonCount,
      (i) => SceneButton(
        id: i,
        label: 'Scene ${i + 1}',
        iconKey: icons[i],
        color: kSceneColors[i],
      ),
    );
  }

  /// Makes a full list of [kButtonCount] buttons. Keeps [saved] buttons in
  /// order (e.g. 8 from an older version) and adds default buttons after them.
  static List<SceneButton> fill(List<SceneButton> saved) {
    final d = defaults();
    return [
      for (var i = 0; i < kButtonCount; i++)
        if (i < saved.length)
          SceneButton(
            id: i,
            label: saved[i].label,
            iconKey: saved[i].iconKey,
            color: saved[i].color,
            sceneId: saved[i].sceneId,
            sceneName: saved[i].sceneName,
            homeId: saved[i].homeId,
            sceneApi: saved[i].sceneApi,
          )
        else
          d[i],
    ];
  }
}
