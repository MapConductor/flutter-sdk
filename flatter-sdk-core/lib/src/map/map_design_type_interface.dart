import 'attribution_rule.dart';

abstract class MapDesignTypeInterface<T> {
  T get id;
  List<AttributionRule> get attributionRules => const [];
  T getValue();
}
