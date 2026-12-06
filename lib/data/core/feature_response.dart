import 'response_meta.dart';

typedef JsonObject = Map<String, Object?>;

class FeatureResponse {
  FeatureResponse(JsonObject body, {this.meta = const ResponseMeta()})
    : body = _freezeObject(body);

  final JsonObject body;
  final ResponseMeta meta;

  static JsonObject _freezeObject(JsonObject value) =>
      Map.unmodifiable(value.map((key, item) => MapEntry(key, _freeze(item))));

  static Object? _freeze(Object? value) => switch (value) {
    JsonObject() => _freezeObject(value),
    List<Object?>() => List<Object?>.unmodifiable(value.map(_freeze)),
    _ => value,
  };
}
