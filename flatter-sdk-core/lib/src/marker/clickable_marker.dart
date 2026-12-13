import 'marker_entity.dart';

extension ClickableMarker<ActualMarker>
    on MarkerEntityInterface<ActualMarker>? {
  MarkerEntityInterface<ActualMarker>? clickableOnly() =>
      this?.state.clickable == true ? this : null;
}
