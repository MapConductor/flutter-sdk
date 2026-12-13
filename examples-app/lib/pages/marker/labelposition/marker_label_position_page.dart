part of '../../../main.dart';

extension MarkerLabelPositionPage on DemoState {
  static const center = GeoPoint.fromLatLong(36.2526, 137.9828);
  static const stepLatitude = .004;
  static const stepLongitude = .007;
  static const positions = [
    ['left top', 'center top', 'right top'],
    ['left center', 'center center', 'right center'],
    ['left bottom', 'center bottom', 'right bottom'],
  ];

  void markerLabelPositionPage() {
    for (final (rowIndex, row) in positions.indexed) {
      for (final (columnIndex, labelPosition) in row.indexed) {
        _addPin(
          GeoPoint.fromLatLong(
            center.latitude + (1 - rowIndex) * stepLatitude,
            center.longitude + (columnIndex - 1) * stepLongitude,
          ),
          labelPosition,
          key: labelPosition,
          icon: DefaultMarkerIcon(
            label: labelPosition == 'center center' ? '信' : '信州大学',
            labelPosition: labelPosition,
            debug: true,
          ),
        );
      }
    }
  }
}
