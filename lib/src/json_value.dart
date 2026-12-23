part of 'json_object.dart';

/// Any JSON value, decoded and checked: a [JsonObject], [JsonList],
/// [JsonString], [JsonNumber], [JsonBoolean] or [JsonNull]. A function that
/// takes one takes a value already decoded, so passing it text does not
/// compile.
///
/// A value handed out by a read knows how the read reached it ([path]), so
/// a refusal from one of its `as` readers names the whole path: `json
/// .value('meta').asObject().string('name')` refuses as `meta.name`. Two
/// reads of the same field each get their own; equality ignores it.
sealed class JsonValue {
  /// [text] decoded as a JSON value of any kind, refusing what
  /// [JsonObject.decode] refuses (a key named twice, an integer past 2^53 -
  /// 1, a number too large for a double or written as a fraction a double
  /// reads as whole, nesting past [jsonObjectNestingLimit], an object of
  /// more than [jsonObjectKeyCountLimit] keys) but accepting any kind of
  /// value.
  factory JsonValue.decode(
    String text, {
    Set<String> integerFieldsAsStrings = const {},
  }) =>
      _valueAt(
        _wrapDecoded(decodeJsonRefusingDuplicateKeysAndUnsafeIntegers(
          text,
          integerFieldsAsStrings: integerFieldsAsStrings,
        )),
        const [],
      );

  /// [text] decoded as [JsonValue.decode] decodes it, replacing each lone
  /// surrogate and noncharacter by U+FFFD as
  /// [JsonObject.decodeReplacingNonInterchangeCharacters] does.
  factory JsonValue.decodeReplacingNonInterchangeCharacters(
    String text, {
    Set<String> integerFieldsAsStrings = const {},
  }) =>
      _valueAt(
        _wrapDecoded(
            decodeCheckedJson(text, integerFieldsAsStrings, replacing: true)),
        const [],
      );

  /// [value], already decoded, as a JSON value: a [JsonValue] is itself,
  /// and a map or list is copied as [JsonObject.parse] copies one, so a
  /// refusal from the copy names a field by position (`{1}[0]`), never by
  /// its key. A later read that names a key in code is refused by that name.
  /// Anything that is not a JSON value (a `DateTime`, `NaN`) is a
  /// [JsonFieldException].
  ///
  /// Not a door for wire text: `jsonDecode` has already kept one of two
  /// keys named the same and rounded an integer past 2^53, so neither can
  /// be refused here. Wire text goes to [JsonValue.decode].
  factory JsonValue.parse(Object? value) => switch (value) {
        final JsonValue v => v,
        _ => _valueAt(
            _frozen(value, const [], 0, _FieldsNamedBy.position, _ValueCount()),
            const []),
      };

  /// How the read that handed out this value reached it, to build a
  /// [JsonFieldException.at] from. Empty for one [JsonValue.decode] made or
  /// [JsonValue.parse] copied from a plain value; a value [JsonValue.parse]
  /// is handed keeps the route it was reached by, which is still true.
  FieldPath get path;

  /// This value, found under [name]: the same value, with [name] in front
  /// of its [path], for a value the code holds inside something it names
  /// that is not a key on the wire (a logbook entry's `decided`, a
  /// program's `input`). A refusal from it, and from every value read from
  /// it, starts with that name: `decided.decision.path`.
  ///
  /// [name] is the code's, never the sender's, as a reader's key is.
  JsonValue under(@mustBeConst String name);

  /// The plain value, as `jsonEncode` writes it, which calls this.
  Object? toJson();

  String asString();

  /// A whole number, as [wholeNumber] reads one.
  int asInteger();

  /// Any finite number, `3` or `3.5`.
  num asNumber();

  bool asBoolean();

  JsonObject asObject();

  JsonList asList();

  /// The string read by [parse], such as an id type's or an enum's `parse`.
  /// A [JsonFieldException] saying it should have been [wanted] when it is
  /// not a string or [parse] refuses it, by returning null or by throwing
  /// anything at all. What it throws is not passed on, since `int.parse` and
  /// its kind carry the value they refused, and an [ArgumentError], a
  /// [StateError] or a stack trace [parse] wrote can carry it as well. So a
  /// bug inside [parse] is refused as a value that is not [wanted], and a
  /// [JsonFieldException] from a [parse] that decodes the string as JSON
  /// itself is replaced too, since its path starts where that inner read
  /// began. A [parse] that returns a `Future` is an [ArgumentError] whatever
  /// the string, since what that Future fails with would arrive after this
  /// returns; the Future's own failure is dropped.
  ///
  /// For a string that holds JSON, [asDecodedJson] keeps the inner read's
  /// paths instead.
  T asParsed<T extends Object>(T? Function(String) parse, WantedPhrase wanted);

  /// The string decoded as JSON, as [JsonValue.decode] decodes text, and
  /// handed out on this value's own [path]. So a refusal from inside it
  /// names the whole way there, `request.body.user.id`, where `body` is the
  /// string field holding the JSON.
  ///
  /// A [JsonFieldException] at this value's path when it is not a string,
  /// or when [JsonValue.decode] would refuse the text. The refusal says why
  /// in checked_json's own words and gives the offset in the string,
  /// repeating nothing the string holds.
  JsonValue asDecodedJson();
}

/// A value that knows how a read reached it.
mixin _Routed {
  /// The steps from where the read began; empty there.
  List<_Step> get _route;

  /// Where this is, from where the read began.
  FieldPath get path => FieldPath._(_route);
}

/// The `as` readers, written once over the value held. It is not itself a
/// [JsonValue], so the six cases stay the only ones a switch must cover.
mixin _ValueReaders on _Routed {
  /// The value as stored: a [JsonObject], a list that refuses changes, or a
  /// string, number, bool or null.
  Object? get _held;

  JsonFieldException _notA(String wanted) =>
      JsonFieldException._at(_route, wanted);

  JsonValue under(@mustBeConst String name) =>
      _valueAt(_held, [_Named(name), ..._route]);

  String asString() => switch (_held) {
        final String s => s,
        _ => throw _notA('a string'),
      };

  int asInteger() => wholeNumber(_held) ?? (throw _notA('an integer'));

  num asNumber() => switch (_held) {
        final num n when n.isFinite => n,
        _ => throw _notA('a finite number'),
      };

  bool asBoolean() => switch (_held) {
        final bool b => b,
        _ => throw _notA('true or false'),
      };

  JsonObject asObject() => switch (_held) {
        // Only a JsonObject holds one: itself, already on its route.
        final JsonObject o => o,
        _ => throw _notA('an object'),
      };

  JsonList asList() => switch (_held) {
        final List<Object?> l => JsonList._(l, _route),
        _ => throw _notA('a list'),
      };

  T asParsed<T extends Object>(T? Function(String) parse, WantedPhrase wanted) {
    final T? value;
    try {
      value = switch (_held) {
        final String s => parse(s),
        _ => null,
      };
    } on Object {
      // Anything thrown may hold the string or a trace written from it.
      throw _notA(wanted.text);
    }
    // What a Future fails with would arrive after this returns, past the
    // catch, so it is dropped and the parse is refused as the caller's
    // mistake, outside the try so it is not taken for a refusal of the value.
    if (value is Future<Object?>) {
      value.ignore();
      throw ArgumentError.value(
          'a parse that returns a Future', 'parse', 'must return its value');
    }
    return value ?? (throw _notA(wanted.text));
  }

  JsonValue asDecodedJson() {
    final text = switch (_held) {
      final String s => s,
      _ => throw _notA('a string of JSON text'),
    };
    final Object? decoded;
    try {
      decoded =
          _wrapDecoded(decodeJsonRefusingDuplicateKeysAndUnsafeIntegers(text));
    } on JsonFieldException {
      // Its path starts inside the text and is not this value's; the
      // limits it enforces were checked before, so this is not expected.
      throw _notA('JSON text');
    } on FormatException catch (e) {
      // decode_json's own messages, which hold limits and never the text.
      final at = e.offset == null ? '' : ', at offset ${e.offset}';
      throw _notA('JSON text (${e.message}$at)');
    }
    return _valueAt(decoded, _route);
  }
}

/// A JSON string.
final class JsonString with _Routed, _ValueReaders implements JsonValue {
  const JsonString._(this.value, [this._route = const []]);

  final String value;

  @override
  final List<_Step> _route;

  @override
  Object? get _held => value;

  @override
  String toJson() => value;

  @override
  bool operator ==(Object other) => other is JsonString && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => value;
}

/// A JSON number, always finite.
final class JsonNumber with _Routed, _ValueReaders implements JsonValue {
  const JsonNumber._(this.value, [this._route = const []]);

  final num value;

  @override
  final List<_Step> _route;

  @override
  Object? get _held => value;

  @override
  num toJson() => value;

  /// Equal as Dart numbers are, so `1` and `1.0` are equal.
  @override
  bool operator ==(Object other) => other is JsonNumber && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => '$value';
}

/// `true` or `false`.
final class JsonBoolean with _Routed, _ValueReaders implements JsonValue {
  const JsonBoolean._(this.value, [this._route = const []]);

  final bool value;

  @override
  final List<_Step> _route;

  @override
  Object? get _held => value;

  @override
  bool toJson() => value;

  @override
  bool operator ==(Object other) =>
      other is JsonBoolean && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => '$value';
}

/// JSON's `null`: a field present with no value, as against an absent one.
final class JsonNull with _Routed, _ValueReaders implements JsonValue {
  const JsonNull._([this._route = const []]);

  @override
  final List<_Step> _route;

  @override
  Object? get _held => null;

  @override
  Null toJson() => null;

  @override
  bool operator ==(Object other) => other is JsonNull;

  @override
  int get hashCode => (JsonNull).hashCode;

  @override
  String toString() => 'null';
}

/// A JSON list, which refuses changes. Each element is handed out as a
/// [JsonValue] that knows its place (`items[2]`), so a refusal from it
/// names the whole path.
///
/// Not a Dart `List`: an element is a [JsonValue], read with its `as`
/// readers, never a plain value tested with `is String`. `jsonEncode` writes
/// it through [toJson].
final class JsonList extends IterableBase<JsonValue>
    with _Routed, _ValueReaders
    implements JsonValue {
  JsonList._(this._elements, [this._route = const []]);

  /// The elements as stored, in a list that refuses changes.
  final List<Object?> _elements;

  @override
  final List<_Step> _route;

  @override
  Object? get _held => _elements;

  @override
  int get length => _elements.length;

  /// The element at [index], as a value that knows its place.
  JsonValue operator [](int index) =>
      _valueAt(_elements[index], [..._route, _Element(index)]);

  @override
  Iterator<JsonValue> get iterator =>
      Iterable.generate(_elements.length, (i) => this[i]).iterator;

  /// The plain elements, an object inside as a [JsonObject], in a list that
  /// refuses changes.
  @override
  List<Object?> toJson() => _elements;

  /// Equal when the elements are, in order, all the way down.
  @override
  bool operator ==(Object other) =>
      other is JsonList && _jsonEquals(_elements, other._elements);

  @override
  int get hashCode => _jsonHash(_elements);
}

/// The stored value [v], reached by [route], as the [JsonValue] for it.
///
/// Written with returns rather than a switch expression, whose type would be
/// the private mixin every case shares rather than [JsonValue].
JsonValue _valueAt(Object? v, List<_Step> route) {
  switch (v) {
    case null:
      return JsonNull._(route);
    case final bool b:
      return JsonBoolean._(b, route);
    case final num n:
      return JsonNumber._(n, route);
    case final String s:
      return JsonString._(s, route);
    case final JsonObject o:
      return o._reachedBy(route);
    case final List<Object?> l:
      return JsonList._(l, route);
  }
  // Every door stores only the kinds above.
  throw StateError('a stored value that is not JSON');
}
