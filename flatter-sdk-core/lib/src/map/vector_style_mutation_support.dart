import 'map_service_registry.dart';
import 'style_mutation.dart';

abstract interface class VectorStyleMutationSupport {
  List<StyleMutation> apply(List<StyleMutation> mutations);
  void clear();
}

final VectorStyleMutationSupportKey =
    MapServiceKey<VectorStyleMutationSupport>();

class StyleMutationStore implements VectorStyleMutationSupport {
  StyleMutationStore(this._applyNow);

  final List<StyleMutation> Function(List<StyleMutation>) _applyNow;
  List<StyleMutation> _current = const [];

  @override
  List<StyleMutation> apply(List<StyleMutation> mutations) {
    final targets = mutations.map((mutation) => mutation.target).toSet();
    final restores = _current
        .where((mutation) => !targets.contains(mutation.target))
        .map((mutation) => mutation.reversed())
        .whereType<StyleMutation>();
    final next = [...restores, ...mutations];
    _current = List.unmodifiable(mutations);
    return _applyNow(next);
  }

  @override
  void clear() {
    final restores = _current
        .map((mutation) => mutation.reversed())
        .whereType<StyleMutation>()
        .toList();
    _current = const [];
    if (restores.isNotEmpty) _applyNow(restores);
  }

  void onStyleLoaded() {
    if (_current.isNotEmpty) _applyNow(_current);
  }

  List<StyleMutation> get applied => _current;
}
