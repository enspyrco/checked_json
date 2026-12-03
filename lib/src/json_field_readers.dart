part of 'json_object.dart';

/// The typed readers, written once over two lookups, so [JsonObject] and
/// [RecordingJsonReader] read a field the same way and only the recorder's
/// lookups note which fields were asked for.
///
/// A plain reader requires its field and throws [JsonFieldException] naming
/// it; its `OrNull` twin takes an absent or null field as null and still
/// rejects one of the wrong type.
mixin _JsonFieldReaders on _Routed {
  /// The value at [k], or null when it is absent.
  Object? _lookup(String k);

  /// Whether [k] is present, even with a null value.
  bool _contains(String k);

  /// Every field, in order, each counted as read.
  Iterable<MapEntry<String, Object?>> _allFields();

  /// A refusal of the field the code named [k], on this object's route.
  JsonFieldException _refused(String k, String wanted) =>
      JsonFieldException._at([..._route, _Named(k)], wanted);

  /// The field [k] as a [JsonValue] on its route, an absent one as
  /// [JsonNull]. The typed readers below read through it, so each rule for
  /// what a string, an integer or a parsed value is lives once, in the `as`
  /// readers, and an absent field is refused as one of the wrong kind.
  JsonValue _field(String k) => _valueAt(_lookup(k), [..._route, _Named(k)]);

  /// The field as a [JsonValue], to read with its `as` readers or to pass
  /// on as a value already decoded. A field present as null is [JsonNull];
  /// an absent one is refused.
  JsonValue value(String k) =>
      _contains(k) ? _field(k) : throw _refused(k, 'present');
  JsonValue? valueOrNull(String k) => _lookup(k) == null ? null : value(k);

  /// Whether [k] is present, even with a null value.
  bool has(String k) => _contains(k);

  /// The field as it was decoded, for a value whose shape the caller reads
  /// with a pattern (one of several kinds) or passes on untouched. An object
  /// inside is a [JsonObject], and a list refuses changes.
  Object? raw(String k) => _lookup(k);

  String string(String k) => _field(k).asString();
  String? stringOrNull(String k) => _lookup(k) == null ? null : string(k);

  /// A whole number, as [wholeNumber] reads one.
  int integer(String k) => _field(k).asInteger();
  int? integerOrNull(String k) => _lookup(k) == null ? null : integer(k);

  /// Any finite number, `3` or `3.5`. JSON has no infinity, but a literal
  /// too large for a double (`1e400`) decodes as one, and `toInt` throws on
  /// it.
  num number(String k) => _field(k).asNumber();
  num? numberOrNull(String k) => _lookup(k) == null ? null : number(k);

  bool boolean(String k) => _field(k).asBoolean();
  bool? booleanOrNull(String k) => _lookup(k) == null ? null : boolean(k);

  /// The nested object, a plain [JsonObject]: inside a [JsonObject.strictly]
  /// its own fields are not recorded, so it is strict only if whatever reads
  /// it uses [JsonObject.strictly] too.
  JsonObject object(String k) => _field(k).asObject();
  JsonObject? objectOrNull(String k) => _lookup(k) == null ? null : object(k);

  /// The field's list itself, which refuses changes.
  List<Object?> list(String k) => _list(k, 'a list');
  List<Object?>? listOrNull(String k) => _lookup(k) == null ? null : list(k);

  /// The list of strings at [k]. An element that is not one is refused by
  /// its place: `tags[3]`.
  List<String> strings(String k) => List.unmodifiable([
        for (final (i, x) in _list(k, 'a list of strings').indexed)
          x is String
              ? x
              : throw JsonFieldException._at(
                  [..._route, _Named(k), _Element(i)], 'a string'),
      ]);
  List<String>? stringsOrNull(String k) =>
      _lookup(k) == null ? null : strings(k);

  /// The list of objects at [k], each knowing its place. An element that is
  /// not one is refused by its place: `quotes[3]`.
  List<JsonObject> objects(String k) => List.unmodifiable([
        for (final (i, x) in _list(k, 'a list of objects').indexed)
          _valueAt(x, [..._route, _Named(k), _Element(i)]).asObject(),
      ]);
  List<JsonObject>? objectsOrNull(String k) =>
      _lookup(k) == null ? null : objects(k);

  /// The string field [k] read by [parse], such as an id type's or an enum's
  /// `parse`. A [JsonFieldException] saying it should have been [wanted]
  /// (`a message id`) when it is absent, not a string, or one [parse]
  /// refuses, by returning null or by throwing a [FormatException]. A thrown
  /// one is not passed on, as [JsonValue.asParsed] says.
  T parsed<T extends Object>(
    String k,
    T? Function(String) parse,
    String wanted,
  ) =>
      _field(k).asParsed(parse, wanted);

  T? parsedOrNull<T extends Object>(
    String k,
    T? Function(String) parse,
    String wanted,
  ) =>
      _lookup(k) == null ? null : parsed(k, parse, wanted);

  /// The one of [values] whose [name] is the string field [k], as a marker
  /// that says which kind of value an object holds is read. Otherwise a
  /// [JsonFieldException] listing every name it could have been.
  T oneOf<T extends Object>(
    String k,
    Iterable<T> values,
    String Function(T) name,
  ) {
    final s = _lookup(k);
    // Read once: an Iterable that can be walked only once would otherwise
    // be spent before the refusal lists the names.
    final all = values.toList();
    for (final v in all) {
      if (name(v) == s) return v;
    }
    throw _refused(
        k, 'one of ${[for (final v in all) '`${name(v)}`'].join(', ')}');
  }

  /// The nested object at [k] decoded by [fromJson], which is handed it as
  /// [object] hands it out, so a refusal from its readers names the whole
  /// path: `quote.text`, not `text`.
  T decoded<T>(String k, T Function(JsonObject) fromJson) =>
      fromJson(object(k));

  T? decodedOrNull<T extends Object>(
    String k,
    T Function(JsonObject) fromJson,
  ) =>
      _lookup(k) == null ? null : decoded(k, fromJson);

  /// Each object in the list at [k] decoded by [fromJson], handed each as
  /// [objects] hands it out, so a refusal names `quotes[2].text`. The list
  /// refuses changes.
  List<T> decodedList<T>(String k, T Function(JsonObject) fromJson) =>
      List.unmodifiable([for (final o in objects(k)) fromJson(o)]);

  /// Every field of this object, for one used as a dictionary, whose keys
  /// are data rather than names the code knows (a table keyed by address or
  /// by sign-in name).
  ///
  /// [read] is handed each value in order, reached by its position among
  /// the fields and never by its key, so a refusal from it names
  /// `table{3}.name` and not the sender's key. Each key comes back beside
  /// what [read] made of its value, with [where] to refuse the key by when
  /// the caller parses it: `JsonFieldException.at(where, 'a sign-in name')`.
  /// Two keys that parse to the same thing are the caller's to refuse, by
  /// their two positions.
  ///
  /// A position counts fields in the order they were decoded, so it says
  /// where a field is in this decoded text, and not who it is: the same
  /// field can have another position after the object is written again.
  ///
  /// Inside [JsonObject.strictly], every field counts as read.
  List<({FieldPath where, String key, T value})> decodedFields<T>(
    T Function(JsonValue value) read,
  ) =>
      List.unmodifiable([
        for (final (i, MapEntry(:key, :value)) in _allFields().indexed)
          () {
            final route = [..._route, _Positioned(i)];
            return (
              where: FieldPath._(route),
              key: key,
              value: read(_valueAt(value, route)),
            );
          }(),
      ]);

  /// The field as a list, or a [JsonFieldException] saying it should have
  /// been [wanted], so a reader of a list of something names the whole shape
  /// whichever way the field is wrong.
  List<Object?> _list(String k, String wanted) => switch (_lookup(k)) {
        final List<Object?> l => l,
        _ => throw _refused(k, wanted),
      };
}

/// A [JsonObject] read inside [JsonObject.strictly], which notes every field
/// it is asked for, even one that is absent, so that any field it was never
/// asked for can be refused. It has the readers alone: no `keys`, no map, no
/// way to look at a field without it being noted.
///
/// It is closed once its object has been checked, and a read after that
/// throws a [StateError], since that read came too late to count.
final class RecordingJsonReader with _Routed, _JsonFieldReaders {
  RecordingJsonReader._(this._json);

  final JsonObject _json;
  final _asked = <String>{};

  @override
  List<_Step> get _route => _json._route;

  @override
  Iterable<MapEntry<String, Object?>> _allFields() {
    // Checked here as well as per key, so a read of an empty object after
    // the check is refused too.
    if (_closed) {
      throw StateError('every field read after its object was checked: keep '
          'no reader past the strictly that made it');
    }
    // Added directly rather than through _note, whose message names the
    // key: these keys are the sender's.
    _asked.addAll(_json._fields.keys);
    return _json._fields.entries;
  }

  var _closed = false;

  void _note(String k) {
    if (_closed) {
      // Written as a path is, quoted if need be, so it is one line.
      throw StateError(
          '`${FieldPath._([_Named(k)])}` read after its object was checked: '
          'keep no reader past the strictly that made it');
    }
    _asked.add(k);
  }

  @override
  Object? _lookup(String k) {
    _note(k);
    return _json._fields[k];
  }

  @override
  bool _contains(String k) {
    _note(k);
    return _json._fields.containsKey(k);
  }
}
