import 'dart:convert';
import 'map_camera_position_base.dart';
import 'map_paddings_impl.dart';
import 'map_view_state.dart';
import 'map_view_state_bundle.dart';

/// Typed state conversion shared by providers, independent of the JSON transport.
class Saver<T, Saved> {
  const Saver({required this.save, required this.restore});
  final Saved Function(T state) save;
  final T Function(Saved storedData) restore;
}

abstract class BaseMapViewSaver<T extends MapViewStateInterface<Object?>> {
  const BaseMapViewSaver();
  void saveMapDesign(T state, Bundle bundle);
  T createState(String stateId, Bundle? mapDesignBundle,
      MapCameraPosition cameraPosition);
  String getStateId(T state) => state.id;
  MapPaddingsInterface? getCameraPaddings() => null;

  Saver<T, Bundle> createSaver() =>
      Saver(save: _saveBundle, restore: _restoreBundle);

  Bundle _saveBundle(T state) {
    final camera = MapViewStateBundle.cameraToBundle(state.cameraPosition);
    final Bundle design = {};
    saveMapDesign(state, design);
    return {
      'stateId': getStateId(state),
      'mapDesign': design,
      'camera': camera,
      MapViewStateBundle.KEY_UI_SETTINGS:
          MapViewStateBundle.uiSettingsToBundle(state.uiSettings),
    };
  }

  T _restoreBundle(Bundle data) {
    final legacy = !data.containsKey('stateId') && data.containsKey('id');
    final id = data[legacy ? 'id' : 'stateId'];
    if (id is! String) throw const FormatException('Missing map stateId');
    final camera = MapViewStateBundle.cameraFromBundle(
        legacy ? data : data['camera'] as Bundle?,
        fallbackPaddings: getCameraPaddings());
    final state =
        createState(id, legacy ? data : data['mapDesign'] as Bundle?, camera);
    final settings = MapViewStateBundle.uiSettingsFromBundle(
        legacy ? data : data[MapViewStateBundle.KEY_UI_SETTINGS] as Bundle?);
    if (settings != null) state.uiSettings = settings;
    return state;
  }

  String save(T state) => jsonEncode(createSaver().save(state));
  T restore(String saved) => createSaver().restore(jsonDecode(saved) as Bundle);
}
