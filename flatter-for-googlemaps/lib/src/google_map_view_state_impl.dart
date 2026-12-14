import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter/foundation.dart';

import 'google_map_design.dart';
import 'google_map_view_controller_interface.dart';
import 'google_map_view_holder.dart';

abstract interface class GoogleMapViewStateInterface
    implements MapViewStateInterface<GoogleMapDesignType> {}

/// android-sdk の `GoogleMapViewState`。
class GoogleMapViewState extends MapViewState<GoogleMapDesignType>
    implements GoogleMapViewStateInterface {
  GoogleMapViewState({
    this.id = 'googlemaps',
    GoogleMapDesignType? mapDesignType,
    MapCameraPosition? cameraPosition,
    MapCameraPosition? initialCameraPosition,
  }) : _mapDesignType = mapDesignType ?? GoogleMapDesign.Normal,
       super(initialCameraPosition: cameraPosition ?? initialCameraPosition) {
    if (cameraPosition != null && initialCameraPosition != null) {
      throw ArgumentError(
        'Specify either cameraPosition or initialCameraPosition',
      );
    }
  }

  @override
  final String id;

  GoogleMapDesignType _mapDesignType;
  late final _designChanged = ValueNotifier<GoogleMapDesignType>(
    _mapDesignType,
  );

  /// Notifies when the design changes (Compose observes the state instead).
  Listenable get designChanged => _designChanged;

  @override
  GoogleMapDesignType get mapDesignType => _mapDesignType;

  @override
  set mapDesignType(GoogleMapDesignType value) {
    _setDesign(value);
    _controller?.setMapDesignType(value);
  }

  // Read through the base so that letting go of the controller there leaves
  // nothing behind here.
  GoogleMapViewControllerInterface? get _controller {
    final controller = attachedMapController;
    return controller is GoogleMapViewControllerInterface ? controller : null;
  }

  void setController(
    GoogleMapViewControllerInterface controller, {
    bool moveToInitialCamera = true,
  }) {
    // コントローラが覚えているデザインを state のものにしておく。既定の None のままだと、
    // 変更リスナーを繋いだ時点で None が state へ返ってきて、復元したデザインを潰す。
    // 地図は state の mapType で作られているので、地図の見た目は変わらない。
    controller.setMapDesignType(_mapDesignType);
    attachController(controller, moveToInitialCamera: moveToInitialCamera);
  }

  /// [setController], then the design listener, in android-sdk's
  /// `GoogleMapView` order. The listener reports the controller's design at
  /// once, so connecting it first would hand the controller's default None to
  /// the state and [setController] would then switch the base map off.
  void connectController(
    GoogleMapViewControllerInterface controller, {
    bool moveToInitialCamera = true,
  }) {
    setController(controller, moveToInitialCamera: moveToInitialCamera);
    controller.setMapDesignTypeChangeListener(onMapDesignTypeChange);
  }

  void onMapDesignTypeChange(GoogleMapDesignType value) {
    // 地図から読み戻した値は mapType（int）から作った定義済みデザインで、attributionRules を
    // 持たない。同じ mapType なら、アプリが渡した（あるいは復元した）デザインを残す。
    if (value.getValue() == _mapDesignType.getValue()) return;
    _setDesign(value);
  }

  void _setDesign(GoogleMapDesignType value) {
    if (identical(_mapDesignType, value)) return;
    _mapDesignType = value;
    _designChanged.value = value;
  }

  /// 戻り型をこのプロバイダのホルダーへ絞る（アプリが `?.map` を取れる形を保つため）。
  @override
  GoogleMapViewHolder? getMapViewHolder() {
    final holder = super.getMapViewHolder();
    return holder is GoogleMapViewHolder ? holder : null;
  }

  void updateCameraPosition(MapCameraPosition cameraPosition) =>
      setCameraPositionInternal(cameraPosition);
}

typedef GoogleMapViewStateImpl = GoogleMapViewState;

/// android-sdk の `GoogleMapViewSaver`。
class GoogleMapViewSaver extends BaseMapViewSaver<GoogleMapViewState> {
  const GoogleMapViewSaver();

  @override
  void saveMapDesign(GoogleMapViewState state, Bundle bundle) {
    final design = state.mapDesignType;
    bundle['id'] = design.id;
    // 定義済み（Normal など）以外は Custom として戻す。id だけだと Custom の
    // attributionRules が落ち、定義に無い id は None になってしまう。
    bundle[_KEY_CUSTOM] = !identical(
      design,
      GoogleMapDesign.toMapDesignType(design.id),
    );
    MapViewStateBundle.putAttributionRules(bundle, design.attributionRules);
  }

  @override
  GoogleMapViewState createState(
    String stateId,
    Bundle? mapDesignBundle,
    MapCameraPosition cameraPosition,
  ) {
    final id = mapDesignBundle?['id'] as int? ?? GoogleMapDesign.Normal.id;
    final design = mapDesignBundle?[_KEY_CUSTOM] == true
        ? GoogleMapDesign.Custom(
            id,
            attributionRules: MapViewStateBundle.getAttributionRules(
              mapDesignBundle!,
            ),
          )
        : GoogleMapDesign.Create(id);
    return GoogleMapViewState(
      id: stateId,
      mapDesignType: design,
      cameraPosition: cameraPosition,
    );
  }
}

const _KEY_CUSTOM = 'custom';
