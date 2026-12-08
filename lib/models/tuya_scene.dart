/// Which Tuya API a scene came from. Trigger must use the same one.
enum SceneApi { v2, legacy }

/// One SmartLife Tap-to-Run scene.
class TuyaScene {
  const TuyaScene({
    required this.id,
    required this.name,
    required this.homeId,
    required this.api,
  });

  final String id;
  final String name;
  final String homeId;
  final SceneApi api;

  Map<String, String> toJson() => {'id': id, 'name': name, 'homeId': homeId, 'api': api.name};

  factory TuyaScene.fromJson(Map<String, dynamic> j) => TuyaScene(
        id: j['id'] as String,
        name: j['name'] as String,
        homeId: (j['homeId'] as String?) ?? '',
        api: j['api'] == 'legacy' ? SceneApi.legacy : SceneApi.v2,
      );
}
