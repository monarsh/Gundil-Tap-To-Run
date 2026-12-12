import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The 4 Android targets. Each one is a Gradle product flavor.
enum DeviceType { phone, tablet, car, universal }

/// Layout and behaviour rules for one device type.
class DeviceProfile {
  const DeviceProfile({
    required this.type,
    required this.orientations,
    required this.textScale,
    required this.keepScreenOn,
    required this.highContrast,
  });

  final DeviceType type;
  final List<DeviceOrientation> orientations;
  final double textScale;
  final bool keepScreenOn;
  final bool highContrast;

  String get label => switch (type) {
        DeviceType.phone => 'Phone',
        DeviceType.tablet => 'Tablet',
        DeviceType.car => 'Car',
        DeviceType.universal => 'Universal',
      };

  /// Grid shape for the 10 buttons: (columns, rows).
  /// Landscape screens use 5 x 2. Portrait screens use 2 x 5.
  (int, int) gridFor(double width, double height) {
    if (type == DeviceType.car) return (5, 2);
    if (type == DeviceType.phone) return (2, 5);
    return width >= height ? (5, 2) : (2, 5);
  }

  static DeviceProfile of(DeviceType type) => switch (type) {
        DeviceType.phone => const DeviceProfile(
            type: DeviceType.phone,
            orientations: [DeviceOrientation.portraitUp],
            textScale: 1.0,
            keepScreenOn: false,
            highContrast: false,
          ),
        DeviceType.tablet => const DeviceProfile(
            type: DeviceType.tablet,
            orientations: [],
            textScale: 1.2,
            keepScreenOn: false,
            highContrast: false,
          ),
        DeviceType.car => const DeviceProfile(
            type: DeviceType.car,
            orientations: [
              DeviceOrientation.landscapeLeft,
              DeviceOrientation.landscapeRight,
            ],
            textScale: 1.35,
            keepScreenOn: true,
            highContrast: true,
          ),
        DeviceType.universal => const DeviceProfile(
            type: DeviceType.universal,
            orientations: [],
            textScale: 1.0,
            keepScreenOn: false,
            highContrast: false,
          ),
      };

  /// Finds the flavor. Order: --dart-define=FLAVOR, Android flavor,
  /// web query parameter ?flavor=, then universal.
  static DeviceProfile current() {
    const defined = String.fromEnvironment('FLAVOR');
    String? name = defined.isNotEmpty ? defined : appFlavor;
    if ((name == null || name.isEmpty) && kIsWeb) {
      name = Uri.base.queryParameters['flavor'];
    }
    final type = DeviceType.values.firstWhere(
      (t) => t.name == name,
      orElse: () => DeviceType.universal,
    );
    return of(type);
  }
}
