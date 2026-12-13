part of '../../../main.dart';

class StoreInfo {
  StoreInfo.fromJson(Json json)
    : name = json['name'],
      address = json['address'],
      instore = json['instore'],
      driveThrough = json['driveThrough'],
      onlyReserved = json['onlyReserved'],
      store = json['store'];
  final String name, address, store;
  final bool instore, driveThrough, onlyReserved;
}

Future<List<MarkerState>> starbucksHIList() async {
  final rows = jsonDecode(
    await rootBundle.loadString('assets/starbucks_hi.json'),
  ) as List;
  return [
    for (final (i, r) in rows.indexed)
      MarkerState(
        id: 'store-$i',
        position: GeoPoint.fromLatLong(r['latitude'], r['longitude']),
        extra: StoreInfo.fromJson(r),
      ),
  ];
}
