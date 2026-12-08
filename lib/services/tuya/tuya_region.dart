/// Tuya Cloud data centers. The project must use the same data center
/// as the linked SmartLife account.
enum TuyaRegion {
  centralEurope('Central Europe', 'openapi.tuyaeu.com'),
  westernEurope('Western Europe', 'openapi-weaz.tuyaeu.com'),
  westernAmerica('Western America', 'openapi.tuyaus.com'),
  easternAmerica('Eastern America', 'openapi-ueaz.tuyaus.com'),
  singapore('Singapore', 'openapi-sg.iotbing.com'),
  india('India', 'openapi.tuyain.com'),
  china('China', 'openapi.tuyacn.com');

  const TuyaRegion(this.label, this.host);

  final String label;
  final String host;

  static TuyaRegion byName(String? name) => TuyaRegion.values
      .firstWhere((r) => r.name == name, orElse: () => TuyaRegion.centralEurope);
}
