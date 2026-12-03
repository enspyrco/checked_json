import 'dart:collection';

import 'decode_json.dart';

part 'json_field_readers.dart';

/// A JSON object: string keys, JSON values, read through the readers below.
/// Holding one means the shape was checked, so nothing downstream checks it
/// again, and nothing can change it, all the way down.
///
/// The map inside is private, so code outside this library cannot wrap an
/// unchecked value in one. A value from outside becomes one through a door
/// that checks it: [JsonObject.decode] for wire text, [parse] for a value
/// that is already decoded, and [object] or [objects] for one nested in
/// another. An object we build ourselves, for a `toJson`, is [JsonObject.of]
/// a map, or a [MutableJsonObject] built up field by field and then
/// [MutableJsonObject.toJsonObject].
///
/// A plain reader requires its field and throws [JsonFieldException] naming it;
/// its `OrNull` twin takes an absent or null field as null and still rejects
/// one of the wrong type. A default for an absent field is the caller's `??`,
/// so the default sits where it is used.
///
/// It is a map that refuses changes, so `jsonEncode`, a map pattern and a
/// test's map matcher each read it as one. A field is still read through a
/// reader, which checks its type; one object is made from others with
/// [withFields], [JsonObject.merge] and [without].
///
/// Every object inside is a [JsonObject] and every list inside refuses
/// changes, so nothing reached through one can be changed either. No one
/// outside holds the map inside: [JsonObject.of] and [parse] copy what they
/// are given, and [JsonObject.decode] wraps a map only it has seen.
///
/// A map is never a [JsonObject] at runtime, so `map as JsonObject` throws
/// and `map is JsonObject` is false: the doors are the only way in.
final class JsonObject extends UnmodifiableMapBase<String, Object?>
    with _JsonFieldReaders {
  const JsonObject._(this._fields, this._depth, [this._route = const []]);

  /// [fields], already frozen, as a [JsonObject] whose depth is measured.
  JsonObject._frozen(Map<String, Object?> fields)
      : this._(fields, 1 + _deepestValue(fields.values));

  final Map<String, Object?> _fields;

  /// How the walk that handed out this object reached it (`quote`,
  /// `quotes[2]`), so a refusal from one of its readers names the whole
  /// path. Each read of a nested object wraps the same fields with its own
  /// route; a stored object has none, since one object can sit at many
  /// places, and storing one drops its route.
  @override
  final List<_Step> _route;

  /// These fields, reached by [route].
  JsonObject _reachedBy(List<_Step> route) =>
      JsonObject._(_fields, _depth, List.unmodifiable(route));

  /// These fields with no route, for storing inside another object.
  JsonObject get _unrouted =>
      _route.isEmpty ? this : JsonObject._(_fields, _depth);

  /// How many objects and lists deep this one goes, counting itself: `{}`
  /// is 1 and `{"a": [{}]}` is 3. Never more than [jsonObjectNestingLimit].
  final int _depth;

  /// A copy of [fields], all the way down, as a `toJson` returns one.
  ///
  /// Every value must be one `jsonEncode` writes as it is: null, a bool, a
  /// finite number, a string, a list, or an object whose keys are strings.
  /// Anything else (a `DateTime`, `NaN`) is a [JsonFieldException] whose
  /// [JsonFieldException.field] is where it is (`a.b[2]`), raised here
  /// rather than by a later `jsonEncode`. A key that is not a string is
  /// never turned into one, since `1` and `'1'` would then collide. Field
  /// and list order are kept.
  ///
  /// A [JsonObject] inside is kept as it is, since it cannot change.
  ///
  /// For an object our own code builds, whose keys it wrote, so a refusal
  /// names them. A value from outside goes through [parse], whose refusals
  /// never repeat the sender's keys.
  factory JsonObject.of(Map<String, Object?> fields) =>
      JsonObject._frozen(_frozenFields(fields, _FieldsNamedBy.key));

  @override
  Object? operator [](Object? key) => _fields[key];

  @override
  bool containsKey(Object? key) => _fields.containsKey(key);

  @override
  int get length => _fields.length;

  @override
  bool get isEmpty => _fields.isEmpty;

  @override
  Iterable<MapEntry<String, Object?>> get entries => _fields.entries;

  /// Two objects are equal when they have the same fields with equal values,
  /// in any order, all the way down; `1` and `1.0` are equal, as in Dart.
  @override
  bool operator ==(Object other) =>
      other is JsonObject && _jsonEquals(_fields, other._fields);

  @override
  int get hashCode => _jsonHash(_fields);

  @override
  String toString() => _fields.toString();

  /// The object with no fields.
  static const empty = JsonObject._({}, 1);

  /// One object with the fields of each of [parts], in order: a later part's
  /// field takes the place of an earlier one's.
  factory JsonObject.merge(Iterable<JsonObject> parts) => JsonObject._frozen(
      Map.unmodifiable({for (final p in parts) ...p._fields}));

  /// [text] decoded as a JSON object. A [FormatException] when it is not
  /// JSON, is JSON of another kind (a list, a string, a number, null), names
  /// a key twice in one object, or has an integer past 2^53 - 1; see
  /// [decodeJsonRefusingDuplicateKeysAndUnsafeIntegers], which also says how
  /// a field named in [integerFieldsAsStrings] is read: an integer there,
  /// such as a 64-bit id, comes back as a string of its digits.
  factory JsonObject.decode(
    String text, {
    Set<String> integerFieldsAsStrings = const {},
  }) =>
      switch (decodeJsonRefusingDuplicateKeysAndUnsafeIntegers(
        text,
        integerFieldsAsStrings: integerFieldsAsStrings,
      )) {
        final Map<String, Object?> m => _wrapDecodedObject(m),
        _ => throw const FormatException('not a JSON object'),
      };

  /// [value] as a JSON object, or null when it is anything else. For a
  /// value that is already decoded: one element of a decoded list, or a
  /// message whose kind is not known until it is looked at.
  ///
  /// A map is copied as [JsonObject.of] copies one, since whoever passed it
  /// may still hold it; a [JsonObject] is itself. Its keys are taken to be
  /// the sender's, so a refusal names a field by its position (`{1}[0]`),
  /// never by its key.
  ///
  /// The test is the map's runtime type, which `jsonDecode` always makes
  /// string-keyed. A `Map<dynamic, dynamic>`, as YAML and Flutter platform
  /// channels deliver one, is not a JSON object here even when every key is
  /// a string: copy it with `Map<String, Object?>.from` first.
  static JsonObject? parse(Object? value) => switch (value) {
        final JsonObject o => o,
        final Map<String, Object?> m =>
          JsonObject._frozen(_frozenFields(m, _FieldsNamedBy.position)),
        _ => null,
      };

  @override
  Object? _lookup(String k) => _fields[k];

  @override
  bool _contains(String k) => _fields.containsKey(k);

  /// What [build] makes of this object, read strictly: any field [build]
  /// never asks [RecordingJsonReader] for is refused with a
  /// [JsonFieldException], so the fields a decoder reads are the only ones
  /// it accepts, written once. The refusal counts the unread fields and
  /// never names them, since their keys are the sender's.
  ///
  /// A field counts as read when a reader is asked for it, even when it is
  /// absent ([RecordingJsonReader.has] too), so an optional field is
  /// accepted. A field read only in some cases is refused in the others:
  /// if [build] reads `y` only when `x` is true, a `y` beside a false `x` is
  /// refused, since there it means nothing.
  ///
  /// An `OrNull` reader takes a field present as null the same as an absent
  /// one. To refuse an explicit null as well, ask [RecordingJsonReader.has]
  /// first: `r.has('rules') ? r.object('rules') : null`.
  ///
  /// An object with several kinds reads the field that says which, with
  /// [RecordingJsonReader.oneOf] or [RecordingJsonReader.parsed] into an
  /// enum, and switches on it, so the compiler checks every kind is built:
  ///
  /// ```dart
  /// json.strictly((r) => switch (r.parsed('case', Case.parse, 'a case')) {
  ///   Case.edited => Edited(text: r.string('text')),
  ///   Case.deleted => const Deleted(),
  /// });
  /// ```
  ///
  /// A nested object from [RecordingJsonReader.object] is a plain
  /// [JsonObject], strict only if its own decoder uses [strictly]; read it
  /// with [RecordingJsonReader.decoded] so its refusals name the whole path.
  T strictly<T>(T Function(RecordingJsonReader r) build) {
    final r = RecordingJsonReader._(this);
    final T built;
    try {
      built = build(r);
    } finally {
      r._closed = true;
    }
    // The unread keys are the sender's own words, so the refusal counts them
    // rather than naming them.
    final unread = _fields.keys.where((k) => !r._asked.contains(k)).length;
    if (unread > 0) {
      throw JsonFieldException._located(
          _route, 'limited to the fields its decoder reads ($unread more)');
    }
    return built;
  }

  /// The field names, for an object used as a dictionary, whose keys are
  /// data rather than names the code knows. Read each value with a reader.
  @override
  Iterable<String> get keys => _fields.keys;

  /// This object with [more] laid over it: a new field is added after the
  /// existing ones, and one already present takes the new value in place.
  /// [more] is copied as [JsonObject.of] copies a map.
  JsonObject withFields(Map<String, Object?> more) =>
      JsonObject._frozen(Map.unmodifiable(
          {..._fields, ..._frozenFields(more, _FieldsNamedBy.key)}));

  /// This object without the fields named in [keys]. A name that is absent
  /// is passed over.
  JsonObject without(Iterable<String> keys) {
    final drop = keys.toSet();
    return JsonObject._frozen(Map.unmodifiable({
      for (final MapEntry(:key, :value) in _fields.entries)
        if (!drop.contains(key)) key: value,
    }));
  }

  /// A [MutableJsonObject] holding these fields, to change and then turn
  /// back into a [JsonObject].
  MutableJsonObject toMutable() => MutableJsonObject(this);

  /// This object, for a parameter declared as a [Map], as some other
  /// package's API is. A read from it is unchecked, which is what the name
  /// says.
  Map<String, Object?> asUncheckedMap() => this;
}

/// A JSON object that can change, for building one field by field. Turn it
/// into a [JsonObject] with [toJsonObject].
///
/// Each value is checked and copied when it is written, as [JsonObject.of]
/// checks and copies one, so a `DateTime` or `NaN` is a
/// [JsonFieldException] at the line that wrote it. An object or list inside
/// cannot change once written: to change one, build it again and write it
/// again.
///
/// It is not a [JsonObject], and equality is identity, since its fields can
/// change after it is put in a set.
final class MutableJsonObject extends MapBase<String, Object?> {
  /// An object holding the fields of [fields], each checked and copied.
  MutableJsonObject([Map<String, Object?> fields = const {}]) {
    addAll(fields);
  }

  final _fields = <String, Object?>{};

  @override
  Object? operator [](Object? key) => _fields[key];

  /// Sets [key] to a copy of [value], refused unless it is a JSON value.
  @override
  void operator []=(String key, Object? value) =>
      _fields[key] = _frozen(value, [_Named(key)], 1, _FieldsNamedBy.key);

  @override
  Object? remove(Object? key) => _fields.remove(key);

  @override
  void clear() => _fields.clear();

  @override
  bool containsKey(Object? key) => _fields.containsKey(key);

  @override
  int get length => _fields.length;

  @override
  Iterable<String> get keys => _fields.keys;

  /// The fields as they are now, as a [JsonObject]. A later change to this
  /// object does not reach it.
  JsonObject toJsonObject() => JsonObject._frozen(Map.unmodifiable(_fields));
}

/// A field that is absent, or present but not the shape its reader asked
/// for.
///
/// A [FormatException], so code that catches those still does. A reader that
/// wants to tell "this field is wrong" apart from any other failure catches
/// this type alone.
///
/// It repeats only what the decoding code wrote: [field] is built from the
/// names the code asked for and from positions, and no value or text
/// appears in it or the message. A name the code asked for is whatever it
/// passed, so a dictionary read over the sender's keys (`table.number(k)`)
/// names that key.
final class JsonFieldException extends FormatException {
  /// A refusal of the field at [field], a path the calling code wrote
  /// (`inputs.$key`); an empty one means the object itself.
  JsonFieldException(String field, String wanted)
      : this._at([if (field.isNotEmpty) _Written(field)], wanted);

  /// A refusal at [path], relative to the object being read when it was
  /// made, so [_JsonFieldReaders.decoded] puts that object's route in front.
  JsonFieldException._at(List<_Step> path, String wanted)
      : this._rendered(
            List.unmodifiable(path), _render(path), wanted, false);

  /// A refusal at [path], already the whole route from where the walk
  /// began, so no enclosing reader adds to it.
  JsonFieldException._located(List<_Step> path, String wanted)
      : this._rendered(List.unmodifiable(path), _render(path), wanted, true);

  JsonFieldException._rendered(
      this._path, this.field, this.wanted, this._isLocated)
      : super(field.isEmpty
            ? 'the object is not $wanted'
            : '`$field` is not $wanted');

  final List<_Step> _path;

  /// Whether [_path] is the whole route, rather than relative to the object
  /// the refusing code was handed.
  final bool _isLocated;

  /// Where the field is, rendered from its path: a name the decoder asked
  /// for (`quote.text`), a list position (`quotes[2]`), or, inside a value
  /// the code did not read by name, a field's position among its object's
  /// fields (`{3}`). A name of anything but letters, digits, `_`, `-` and
  /// `$` is written quoted (`""`, `"a.b"`), with everything outside
  /// printable ASCII escaped, so empty means only the object itself and a
  /// path is always one line.
  final String field;

  /// What the field should have been, as a phrase: `a string`, `a list`.
  final String wanted;

  /// This refusal, found inside the object reached by [route]: a located
  /// refusal is already whole and is itself.
  JsonFieldException _inside(List<_Step> route) => _isLocated
      ? this
      : JsonFieldException._located([...route, ..._path], wanted);
}

/// One step on the way to a refused field.
sealed class _Step {
  const _Step();
}

/// A field the code named.
final class _Named extends _Step {
  const _Named(this.name);
  final String name;
}

/// An element of a list, by index.
final class _Element extends _Step {
  const _Element(this.index);
  final int index;
}

/// A field by its position among its object's fields, for an object whose
/// keys are the sender's.
final class _Positioned extends _Step {
  const _Positioned(this.index);
  final int index;
}

/// A path code outside this package wrote, kept as written.
final class _Written extends _Step {
  const _Written(this.text);
  final String text;
}

/// [path] as one string: `quote.text`, `quotes[2]`, `{1}[0]`.
String _render(List<_Step> path) {
  final out = StringBuffer();
  for (final step in path) {
    switch (step) {
      case _Named(:final name):
        if (out.isNotEmpty) out.write('.');
        out.write(_plainName.hasMatch(name) ? name : _quoted(name));
      case _Written(:final text):
        if (out.isNotEmpty) out.write('.');
        out.write(text);
      case _Element(:final index):
        out.write('[$index]');
      case _Positioned(:final index):
        out.write('{$index}');
    }
  }
  return out.toString();
}

/// A name written as it is: letters, digits, `_`, `-` and `$`. Any other
/// name is [_quoted], so no name reads as part of a path or reaches a log as
/// anything but one line of printable ASCII.
final _plainName = RegExp(r'^[A-Za-z0-9_$-]+$');

/// [name] in double quotes, with `"` and `\` escaped and every character
/// outside printable ASCII (a line break, U+2028, a direction override)
/// written as a `\u` escape.
String _quoted(String name) {
  final out = StringBuffer('"');
  for (final c in name.codeUnits) {
    if (c == 0x22 || c == 0x5C) {
      out
        ..writeCharCode(0x5C)
        ..writeCharCode(c);
    } else if (c >= 0x20 && c < 0x7F) {
      out.writeCharCode(c);
    } else {
      out
        ..writeCharCode(0x5C)
        ..write('u${c.toRadixString(16).padLeft(4, '0')}');
    }
  }
  return (out..write('"')).toString();
}

/// The depth of the deepest of [values], already frozen: a [JsonObject]'s
/// own, a list's one more than its deepest element's, anything else 0.
int _deepestValue(Iterable<Object?> values) {
  var deepest = 0;
  for (final v in values) {
    final d = switch (v) {
      final JsonObject o => o._depth,
      final List<Object?> l => 1 + _deepestValue(l),
      _ => 0,
    };
    if (d > deepest) deepest = d;
  }
  return deepest;
}

/// How a refusal names a field reached through a map's keys.
enum _FieldsNamedBy {
  /// By key (`a.b`), for a map our own code built, whose keys it wrote.
  key,

  /// By position among its object's fields (`{0}{1}`), for a value from
  /// outside, whose keys are the sender's and are never repeated.
  position;

  /// The step to the [i]th field of an object, whose key is [key].
  _Step step(String key, int i) => switch (this) {
        _FieldsNamedBy.key => _Named(key),
        _FieldsNamedBy.position => _Positioned(i),
      };
}

/// [fields] copied for a [JsonObject]: each value as [_frozen] makes it,
/// one level inside the object being made.
Map<String, Object?> _frozenFields(
  Map<String, Object?> fields,
  _FieldsNamedBy by,
) =>
    Map.unmodifiable({
      for (final (i, MapEntry(:key, :value)) in fields.entries.indexed)
        key: _frozen(value, [by.step(key, i)], 1, by),
    });

/// [value], found at [at] with [above] objects and lists around it, copied
/// all the way down: each map into a [JsonObject] and each list into one
/// that refuses changes. A [JsonObject] is kept as it is.
Object? _frozen(
  Object? value,
  List<_Step> at,
  int above,
  _FieldsNamedBy by,
) =>
    switch (value) {
      null || bool() || String() => value,
      final num n when n.isFinite => n,
      final JsonObject o when above + o._depth > jsonObjectNestingLimit =>
        throw _tooDeep(at),
      final JsonObject o => o._unrouted,
      Map<Object?, Object?>() ||
      List<Object?>() when above >= jsonObjectNestingLimit =>
        throw _tooDeep(at),
      final Map<Object?, Object?> m => JsonObject._frozen(Map.unmodifiable({
          for (final (i, MapEntry(:key, :value)) in m.entries.indexed)
            _stringKey(key, at): _frozen(
                value, [...at, by.step(_stringKey(key, at), i)], above + 1, by),
        })),
      final List<Object?> l => List<Object?>.unmodifiable([
          for (final (i, x) in l.indexed)
            _frozen(x, [...at, _Element(i)], above + 1, by),
        ]),
      _ => throw JsonFieldException._at(at, 'a JSON value'),
    };

JsonFieldException _tooDeep(List<_Step> at) => JsonFieldException._at(
    at, 'within $jsonObjectNestingLimit levels of objects and lists');

/// [m], fresh from [decodeJsonRefusingDuplicateKeysAndUnsafeIntegers] and
/// seen by no one else, as a [JsonObject] without copying it: each object
/// inside is wrapped in place, and each list is wrapped in a view that
/// refuses changes. That decoder has already refused anything nested past
/// [jsonObjectNestingLimit], so this recursion is bounded.
JsonObject _wrapDecodedObject(Map<String, Object?> m) {
  m.updateAll((_, v) => _wrapDecoded(v));
  return JsonObject._frozen(m);
}

Object? _wrapDecoded(Object? v) {
  switch (v) {
    // jsonDecode reads a literal too large for a double (`1e400`) as
    // infinity, which no JSON object holds and jsonEncode refuses.
    case final double d when !d.isFinite:
      throw const FormatException('a number too large for a double');
    case final Map<String, Object?> m:
      return _wrapDecodedObject(m);
    case final List<Object?> l:
      for (var i = 0; i < l.length; i++) {
        l[i] = _wrapDecoded(l[i]);
      }
      return UnmodifiableListView(l);
    default:
      return v;
  }
}

/// Whether [a] and [b] are the same JSON value: objects by their fields in
/// any order, lists element by element, anything else by `==`.
bool _jsonEquals(Object? a, Object? b) => switch ((a, b)) {
      (final JsonObject x, _) => _jsonEquals(x._fields, b),
      (_, final JsonObject y) => _jsonEquals(a, y._fields),
      (final Map<Object?, Object?> x, final Map<Object?, Object?> y) =>
        x.length == y.length &&
            x.entries.every(
                (e) => y.containsKey(e.key) && _jsonEquals(e.value, y[e.key])),
      (final List<Object?> x, final List<Object?> y) => x.length == y.length &&
          [for (var i = 0; i < x.length; i++) i]
              .every((i) => _jsonEquals(x[i], y[i])),
      _ => a == b,
    };

/// A hash agreeing with [_jsonEquals]: an object's fields are combined
/// without regard to order.
int _jsonHash(Object? v) => switch (v) {
      final JsonObject o => _jsonHash(o._fields),
      final Map<Object?, Object?> m => Object.hashAllUnordered([
          for (final MapEntry(:key, :value) in m.entries)
            Object.hash(key, _jsonHash(value)),
        ]),
      final List<Object?> l => Object.hashAll(l.map(_jsonHash)),
      _ => v.hashCode,
    };

/// [key] of the object at [at], refused unless it is a string.
String _stringKey(Object? key, List<_Step> at) => key is String
    ? key
    : throw JsonFieldException._at(at, 'an object with string keys');

/// [v] as a whole number: `3`, or `3.0` as some writers spell one (and as a
/// web build reads every whole number), but never `3.5`; null for anything
/// else. A double is taken only below 2^53 in size, where it stands for one
/// whole number: 2^53 is also what `9007199254740993.0` decodes to, and far
/// past it `toInt` clamps to the biggest int without saying so.
int? wholeNumber(Object? v) => switch (v) {
      final int n => n,
      final double d
          when d == d.truncateToDouble() && d > -_twoTo53 && d < _twoTo53 =>
        d.toInt(),
      _ => null,
    };

/// 2^53, the first size at which a double no longer pins down one whole
/// number. JavaScript's `Number.MAX_SAFE_INTEGER` is one less, for the same
/// reason.
const _twoTo53 = 9007199254740992.0;
