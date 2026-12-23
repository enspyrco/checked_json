import 'dart:collection';

import 'package:meta/meta.dart' show mustBeConst;

import 'canonical_number.dart';
import 'decode_json.dart';
import 'interchange_text.dart';

part 'json_field_readers.dart';
part 'json_value.dart';
part 'vouched_json.dart';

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
///
/// It is one kind of [JsonValue]. One handed out by a read ([object],
/// [objects], [JsonValue.asObject]) knows how the read reached it ([path]),
/// so its readers' refusals name the whole path: `json.object('meta')
/// .string('name')` refuses as `meta.name`.
final class JsonObject extends UnmodifiableMapBase<String, Object?>
    with _Routed, _JsonFieldReaders, _ValueReaders
    implements JsonValue {
  const JsonObject._(this._fields, this._depth, this._size,
      [this._route = const []]);

  /// [fields], already frozen, as a [JsonObject] whose depth and size are
  /// measured, held with its keys in RFC 8785's order. Refused when it
  /// would stand for more than [jsonValueCountLimit] values.
  JsonObject._frozen(Map<String, Object?> fields)
      : this._measured(_sortedByKey(fields), _measure(fields.values));

  JsonObject._measured(
    Map<String, Object?> fields,
    ({int depth, int size}) inside,
  ) : this._(fields, 1 + inside.depth, 1 + inside.size);

  final Map<String, Object?> _fields;

  /// How the read that handed out this object reached it. Each read of a
  /// nested object wraps the same fields with its own route; a stored object
  /// has none, since one object can sit at many places, and storing one
  /// drops its route.
  @override
  final List<_Step> _route;

  @override
  Object? get _held => this;

  /// This object, which `jsonEncode` writes as the map it is.
  @override
  Map<String, Object?> toJson() => this;

  @override
  JsonObject under(@mustBeConst String name) =>
      _reachedBy([_Named(name), ..._route]);

  /// These fields, reached by [route].
  JsonObject _reachedBy(List<_Step> route) =>
      JsonObject._(_fields, _depth, _size, List.unmodifiable(route));

  /// These fields with no route, for storing inside another object.
  JsonObject get _unrouted =>
      _route.isEmpty ? this : JsonObject._(_fields, _depth, _size);

  /// How many objects and lists deep this one goes, counting itself: `{}`
  /// is 1 and `{"a": [{}]}` is 3. Never more than [jsonObjectNestingLimit].
  final int _depth;

  /// How many values this object stands for, counting itself and every
  /// value inside at every place it appears: `{"a": [1, 2]}` is 4. Never
  /// more than [jsonValueCountLimit], so walking one always ends.
  final int _size;

  /// A copy of [fields], all the way down, as a `toJson` returns one.
  ///
  /// Every value must be one `jsonEncode` writes as it is: null, a bool, a
  /// finite number, a string, a list, or an object whose keys are strings.
  /// Anything else (a `DateTime`, `NaN`) is a [JsonFieldException] whose
  /// [JsonFieldException.path] is where it is (`a.b[2]`), raised here
  /// rather than by a later `jsonEncode`. A key that is not a string is
  /// never turned into one, since `1` and `'1'` would then collide.
  ///
  /// Each object is held in RFC 8785's form, so `jsonEncode` writes the
  /// canonical bytes: keys sorted by UTF-16 code unit, whatever order they
  /// were given in, and a whole double under 2^53 as the int it equals
  /// (`1.0` is `1`). A whole number from 2^53 to 1e21 has no such form and
  /// is refused. List order is kept.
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
  static const empty = JsonObject._({}, 1, 1);

  /// One object with the fields of each of [parts], in order: a later part's
  /// field takes the place of an earlier one's.
  ///
  /// It is not held to [jsonObjectKeyCountLimit], so merging many objects
  /// read from outside makes one map of keys their senders chose.
  ///
  /// It starts a new read, as [withFields] does.
  factory JsonObject.merge(Iterable<JsonObject> parts) => JsonObject._frozen(
      Map.unmodifiable({for (final p in parts) ...p._fields}));

  /// [text] decoded as a JSON object. A [FormatException] when it is not
  /// JSON, is JSON of another kind (a list, a string, a number, null), names
  /// a key twice in one object, has an object of more than
  /// [jsonObjectKeyCountLimit] keys, has an integer past 2^53 - 1, or a
  /// number too large for a double or written as a fraction a double reads
  /// as whole; see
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

  /// [text] decoded as [JsonObject.decode] decodes it, except that a lone
  /// surrogate or a noncharacter in a string, key or value, written plainly
  /// or as a `\u` escape, is replaced by U+FFFD rather than refusing the
  /// whole text. Everything else [JsonObject.decode] refuses is still
  /// refused, and so are two keys of one object that are the same once
  /// replaced.
  ///
  /// For text that records something that already happened (a message a
  /// platform delivered, a program's output, a response), which must be
  /// kept even with a character no JSON object can hold. Text the code is
  /// asked to act on or pass on goes through [JsonObject.decode], which
  /// refuses it.
  factory JsonObject.decodeReplacingNonInterchangeCharacters(
    String text, {
    Set<String> integerFieldsAsStrings = const {},
  }) =>
      switch (
          decodeCheckedJson(text, integerFieldsAsStrings, replacing: true)) {
        final Map<String, Object?> m => _wrapDecodedObject(m),
        _ => throw const FormatException('not a JSON object'),
      };

  /// [value] as a JSON object, or null when it is anything else. For a
  /// value that is already decoded: one element of a decoded list, or a
  /// message whose kind is not known until it is looked at.
  ///
  /// A [JsonObject] is itself, path included, so `JsonObject.parse(json
  /// .valueOrNull('schema'))` still refuses as `schema.properties`; one
  /// from [raw] has no path to keep.
  ///
  /// A map is copied as [JsonObject.of] copies one, since whoever passed it
  /// may still hold it. Its keys are taken to be
  /// the sender's, so a map inside it of more than [jsonObjectKeyCountLimit]
  /// keys is refused, and a refusal from the copy names a field by its position
  /// among the keys sorted, as [decodedFields] counts (`{1}[0]`), never by
  /// its key. A later read that names a key in code is
  /// refused by that name.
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
  /// json.strictly((r) => switch (r.parsed('case', Case.parse, WantedPhrase('a case'))) {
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
      throw JsonFieldException._at(
          _route, 'limited to the fields its decoder reads ($unread more)');
    }
    return built;
  }

  /// The field names, for an object used as a dictionary, whose keys are
  /// data rather than names the code knows. To read its values, use
  /// [decodedFields], whose refusals name a field by position: a reader
  /// handed one of these keys names it.
  @override
  Iterable<String> get keys => _fields.keys;

  @override
  Iterable<MapEntry<String, Object?>> _allFields() => _fields.entries;

  @override
  ({int position, Object? value})? _dataKeyField(String k) {
    if (!_fields.containsKey(k)) return null;
    for (final (i, key) in _fields.keys.indexed) {
      if (key == k) return (position: i, value: _fields[k]);
    }
    return null;
  }

  /// This object with [more] laid over it: a new field is added, and one
  /// already present takes the new value. [more] is copied as
  /// [JsonObject.of] copies a map, and the keys are held sorted as there.
  ///
  /// The result is an object built by code, not reached by a read, so it
  /// starts a new read: a refusal from its readers names its fields from
  /// itself. Only a read hands out a route; [without], [JsonObject.merge]
  /// and [toMutable] build in the same way. Keeping the old route would be
  /// wrong for a field named by position, since adding or dropping a key
  /// renumbers the fields after it.
  JsonObject withFields(Map<String, Object?> more) =>
      JsonObject._frozen(Map.unmodifiable(
          {..._fields, ..._frozenFields(more, _FieldsNamedBy.key)}));

  /// This object without the fields named in [keys]. A name that is absent
  /// is passed over. Like [withFields], it starts a new read.
  JsonObject without(Iterable<String> keys) {
    final drop = keys.toSet();
    return JsonObject._frozen(Map.unmodifiable({
      for (final MapEntry(:key, :value) in _fields.entries)
        if (!drop.contains(key)) key: value,
    }));
  }

  /// A [MutableJsonObject] holding these fields, to change and then turn
  /// back into a [JsonObject], which starts a new read as [withFields] does.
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
      _fields[_interchangeName(key, [_Named(key)])] =
          _frozen(value, [_Named(key)], 1, _FieldsNamedBy.key, _ValueCount());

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
/// It repeats nothing the sender wrote: [path] is built from the names the
/// code asked for, names from a schema the sender did not write
/// ([VouchedText]), and positions, and no value or text the sender wrote
/// appears in it or the message. A name the code asked for is whatever it passed, so code that
/// reads a field by a key it took from the data (`table.number(k)`) names
/// that key; [JsonObject.decodedFields] reads such an object by position
/// instead.
///
/// Its path is the whole way from where the read began, since every value a
/// read hands out carries the way it was reached ([JsonValue.path]), so no
/// code around it adds to the path afterwards.
final class JsonFieldException extends FormatException {
  /// A refusal of the field at [where], saying it should have been
  /// [wanted]. Build [where] from the value being read, so it names the
  /// whole path: `JsonFieldException.at(json.path.named('author'),
  /// WantedPhrase('an actor id'))`. A typed read whose `parse` returns null
  /// is simpler as [JsonObject.parsed], which refuses for you.
  JsonFieldException.at(FieldPath where, WantedPhrase wanted)
      : this._at(where._steps, wanted.text);

  JsonFieldException._at(List<_Step> path, String wanted)
      : this._located(FieldPath._(List.unmodifiable(path)), wanted);

  JsonFieldException._located(this.path, this.wanted)
      : super(path.isEmpty
            ? 'the value is not $wanted'
            : '`$path` is not $wanted');

  /// Where the field is, from where the read began. Its `toString` is the
  /// path as the message writes it. There is no separate string of it, so
  /// code that built a new refusal from an old one's path text has to be
  /// rewritten, rather than quietly writing the path twice.
  final FieldPath path;

  /// What the field should have been, as a phrase: `a string`, `a list`.
  final String wanted;
}

/// What a refused value should have been, as a phrase: `WantedPhrase('a
/// message id')`. A refusal repeats nothing the sender wrote, so the phrase
/// is a constant in the code or is built from what the sender did not
/// write: a schema's bounds and listed values ([VouchedNumber],
/// [VouchedText]). `WantedPhrase(name)` with a `name` read at run time is
/// an analyzer warning, as a reader's variable key is.
final class WantedPhrase {
  const WantedPhrase(@mustBeConst this.text);

  /// `an integer from 1 to 10`, `an integer of at least 1`, `an integer of
  /// at most 10`, `exactly 3`, or `an integer` with neither bound. The
  /// bounds are [VouchedNumber]s, from a schema the sender did not write or
  /// from a constant, so a number the sender sent never reaches a refusal.
  WantedPhrase.integerFrom(VouchedNumber? least, VouchedNumber? most)
      : text = 'an integer${_bounds(least?.value, most?.value, null)}';

  /// As [WantedPhrase.integerFrom], for any finite number.
  WantedPhrase.numberFrom(VouchedNumber? least, VouchedNumber? most)
      : text = 'a number${_bounds(least?.value, most?.value, null)}';

  /// `a string of 1 to 200 code points`, `a string of at least 1 code
  /// point`, `a string of exactly 3 code points`, or `a string`, counting
  /// code points as JSON Schema's `minLength` does.
  WantedPhrase.stringOfCodePoints(VouchedNumber? least, VouchedNumber? most)
      : text = 'a string${_bounds(least?.value, most?.value, 'code point')}';

  /// `a list of 1 to 5 items`, `a list of at least 1 item`, and so on, as
  /// JSON Schema's `minItems` and `maxItems` bound one.
  WantedPhrase.listOfItems(VouchedNumber? least, VouchedNumber? most)
      : text = 'a list${_bounds(least?.value, most?.value, 'item')}';

  /// `one of "fast", "full"`: values a schema the sender did not write
  /// lists, each written as a path writes a quoted name, so each is one
  /// line of printable ASCII. With none listed, `one of no listed values`.
  WantedPhrase.oneOf(Iterable<VouchedText> values)
      : text = values.isEmpty
            ? 'one of no listed values'
            : 'one of ${values.map((v) => _quoted(v.text)).join(', ')}';

  /// The phrase, which a refusal's message writes after `is not`.
  final String text;

  /// The bounds as words after the kind: a count of [unit] when there is
  /// one (` of 1 to 5 items`, ` of at least 1 item`, ` of exactly 3
  /// items`), plain numbers when there is not (` from 1 to 10`, ` of at
  /// least 1`, ` equal to 3`), and nothing with neither bound.
  static String _bounds(num? least, num? most, String? unit) {
    String count(num n) =>
        unit == null ? '$n' : '$n ${n == 1 ? unit : '${unit}s'}';
    return switch ((least, most)) {
      (null, null) => '',
      (final l?, final m?) when l == m =>
        unit == null ? ' equal to $l' : ' of exactly ${count(l)}',
      (final l?, null) => ' of at least ${count(l)}',
      (null, final m?) => ' of at most ${count(m)}',
      (final l?, final m?) =>
        unit == null ? ' from $l to $m' : ' of $l to ${count(m)}',
    };
  }
}

/// Where a value is, from where the read began: `quote.text`, `quotes[2]`,
/// `table{3}.name`. A name of anything but letters, digits, `_`, `-` and `$`
/// is written quoted (`""`, `"a.b"`), with everything outside printable
/// ASCII escaped, so a path is always one line, and empty only where the
/// read began.
///
/// There is no empty one to start from. Each comes from a value's own
/// [JsonValue.path] (or a [JsonObject]'s), which already holds the way the
/// read reached it, so a path built for a refusal cannot leave that out.
final class FieldPath {
  const FieldPath._(this._steps);

  final List<_Step> _steps;

  /// The field the code names [name], inside this one. A key from the
  /// sender is no name the code knows: refuse it by [position].
  FieldPath named(@mustBeConst String name) =>
      FieldPath._([..._steps, _Named(name)]);

  /// The field [name], a name the sender did not write (one the schema a
  /// value is checked against requires), inside this one. See [VouchedText].
  FieldPath vouched(VouchedText name) =>
      FieldPath._([..._steps, _Named(name.text)]);

  /// The list element at [index], inside this one.
  FieldPath element(int index) => FieldPath._([..._steps, _Element(index)]);

  /// The field at [index] among the fields of this object, for one whose
  /// keys are data, counted in the order the object holds them: by key, as
  /// RFC 8785 sorts.
  FieldPath position(int index) => FieldPath._([..._steps, _Positioned(index)]);

  /// Whether this is where the read began.
  bool get isEmpty => _steps.isEmpty;

  @override
  bool operator ==(Object other) =>
      other is FieldPath &&
      other._steps.length == _steps.length &&
      [for (var i = 0; i < _steps.length; i++) i]
          .every((i) => _steps[i] == other._steps[i]);

  @override
  int get hashCode => Object.hashAll(_steps);

  /// The path as a refusal's message writes it.
  @override
  String toString() => _render(_steps);
}

/// One step on the way to a value.
sealed class _Step {
  const _Step();
}

/// A field the code named.
final class _Named extends _Step {
  const _Named(this.name);
  final String name;

  @override
  bool operator ==(Object other) => other is _Named && other.name == name;

  @override
  int get hashCode => Object.hash(_Named, name);
}

/// An element of a list, by index.
final class _Element extends _Step {
  const _Element(this.index);
  final int index;

  @override
  bool operator ==(Object other) => other is _Element && other.index == index;

  @override
  int get hashCode => Object.hash(_Element, index);
}

/// A field by its position among its object's fields, for an object whose
/// keys are data.
final class _Positioned extends _Step {
  const _Positioned(this.index);
  final int index;

  @override
  bool operator ==(Object other) =>
      other is _Positioned && other.index == index;

  @override
  int get hashCode => Object.hash(_Positioned, index);
}

/// [path] as one string: `quote.text`, `quotes[2]`, `{1}[0]`.
String _render(List<_Step> path) {
  final out = StringBuffer();
  for (final step in path) {
    switch (step) {
      case _Named(:final name):
        if (out.isNotEmpty) out.write('.');
        out.write(_plainName.hasMatch(name) ? name : _quoted(name));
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

/// The depth of the deepest of [values], already frozen, and how many
/// values they stand for together: a [JsonObject] its own depth and size, a
/// list one more than its elements', anything else no depth and 1. Refused
/// as soon as the size passes [jsonValueCountLimit]; the depth needs no
/// check, since every door has already held it to [jsonObjectNestingLimit].
({int depth, int size}) _measure(Iterable<Object?> values) {
  var deepest = 0;
  var size = 0;
  for (final v in values) {
    final (:depth, size: one) = switch (v) {
      final JsonObject o => (depth: o._depth, size: o._size),
      final List<Object?> l => switch (_measure(l)) {
          (:final depth, :final size) => (depth: 1 + depth, size: 1 + size),
        },
      _ => (depth: 0, size: 1),
    };
    if (depth > deepest) deepest = depth;
    size += one;
    // One less than the limit, since the object or list holding these
    // values is one more.
    if (size >= jsonValueCountLimit) throw _tooMany(const []);
  }
  return (depth: deepest, size: size);
}

/// How a refusal names a field reached through a map's keys.
enum _FieldsNamedBy {
  /// By key (`a.b`), for a map our own code built, whose keys it wrote.
  key,

  /// By position among its object's fields, sorted by key (`{0}{1}`), for
  /// a value from outside, whose keys are the sender's and are never
  /// repeated.
  position;

  /// The step to the [i]th field of an object, whose key is [key].
  _Step step(String key, int i) => switch (this) {
        _FieldsNamedBy.key => _Named(key),
        _FieldsNamedBy.position => _Positioned(i),
      };
}

/// [fields], the object at [at] with [above] objects and lists around its
/// fields, copied for a [JsonObject]: each key refused unless it is a string
/// of [isInterchangeText], and each value as [_frozen] makes it.
Map<String, Object?> _frozenFields(
  Map<Object?, Object?> fields,
  _FieldsNamedBy by, {
  List<_Step> at = const [],
  int above = 1,
  _ValueCount? count,
}) {
  // The sender chose these keys, so they may have been chosen to collide.
  if (by == _FieldsNamedBy.position &&
      fields.length > jsonObjectKeyCountLimit) {
    throw JsonFieldException._at(
        at, 'an object of at most $jsonObjectKeyCountLimit keys');
  }
  // A copy that starts here counts the object being made as its first value.
  final counted = count ?? (_ValueCount()..add(1, at));
  // Walked in the order the copy holds them, so a position and the place a
  // count passes its limit depend on the fields, not the order they came in.
  final sorted = [
    for (final MapEntry(:key, :value) in fields.entries)
      (_stringKey(key, at), value),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return _heldInKeyOrder([
    for (final (i, (name, value)) in sorted.indexed)
      if ([...at, by.step(name, i)] case final field)
        (
          _interchangeName(name, field),
          _frozen(value, field, above, by, counted)
        ),
  ]);
}

/// [name], the key of the field at [field], refused unless it is
/// [isInterchangeText].
String _interchangeName(String name, List<_Step> field) =>
    isInterchangeText(name)
        ? name
        : throw JsonFieldException._at(field, interchangeNameWanted);

/// How many values one copy has made so far, counting a [JsonObject] it
/// keeps as the values it stands for. It refuses at the place where the
/// count passes [jsonValueCountLimit], so a copy of a value that holds one
/// list at many places stops there, rather than copying it at each.
final class _ValueCount {
  int _made = 0;

  void add(int values, List<_Step> at) {
    _made += values;
    if (_made > jsonValueCountLimit) throw _tooMany(at);
  }
}

/// [value], found at [at] with [above] objects and lists around it, copied
/// all the way down: each map into a [JsonObject] and each list into one
/// that refuses changes. A [JsonObject] is kept as it is. Each value copied
/// is added to [count].
Object? _frozen(
  Object? value,
  List<_Step> at,
  int above,
  _FieldsNamedBy by,
  _ValueCount count,
) {
  count.add(
      switch (value) {
        final JsonObject o => o._size,
        // Counted as the plain value it holds, by the call below.
        JsonValue() => 0,
        _ => 1,
      },
      at);
  return switch (value) {
    null || bool() => value,
    final String s when isInterchangeText(s) => s,
    String() => throw JsonFieldException._at(at, interchangeTextWanted),
    final num n when n.isFinite => canonicalNumber(n) ??
        (throw JsonFieldException._at(at, canonicalNumberWanted)),
    final JsonObject o when above + o._depth > jsonObjectNestingLimit =>
      throw _tooDeep(at),
    final JsonObject o => o._unrouted,
    // Any other value a read handed out is stored as the plain value it
    // holds, with no route. This arm stays below the JsonObject one, whose
    // toJson is itself, so moving it up would recurse without end.
    final JsonValue v => _frozen(v.toJson(), at, above, by, count),
    Map<Object?, Object?>() ||
    List<Object?>() when above >= jsonObjectNestingLimit =>
      throw _tooDeep(at),
    final Map<Object?, Object?> m => JsonObject._frozen(
        _frozenFields(m, by, at: at, above: above + 1, count: count)),
    final List<Object?> l => List<Object?>.unmodifiable([
        for (final (i, x) in l.indexed)
          _frozen(x, [...at, _Element(i)], above + 1, by, count),
      ]),
    _ => throw JsonFieldException._at(at, 'a JSON value'),
  };
}

JsonFieldException _tooDeep(List<_Step> at) => JsonFieldException._at(
    at, 'within $jsonObjectNestingLimit levels of objects and lists');

JsonFieldException _tooMany(List<_Step> at) =>
    JsonFieldException._at(at, 'within $jsonValueCountLimit values in all');

/// [m], fresh from [decodeJsonRefusingDuplicateKeysAndUnsafeIntegers] and
/// seen by no one else, as a [JsonObject]: each object inside is wrapped in
/// place, and each list is wrapped in a view that refuses changes. That
/// decoder has already refused anything nested past
/// [jsonObjectNestingLimit], so this recursion is bounded, and any number
/// too large for a double or one [canonicalNumber] has no form for, so
/// every number here is finite and has one.
JsonObject _wrapDecodedObject(Map<String, Object?> m) =>
    JsonObject._frozen(_heldInKeyOrder([
      for (final MapEntry(:key, :value) in m.entries)
        (key, _wrapDecoded(value)),
    ]));

Object? _wrapDecoded(Object? v) {
  switch (v) {
    case final Map<String, Object?> m:
      return _wrapDecodedObject(m);
    case final List<Object?> l:
      for (var i = 0; i < l.length; i++) {
        l[i] = _wrapDecoded(l[i]);
      }
      return UnmodifiableListView(l);
    // A whole double the decoder read (`2.0`) is kept as the int it equals.
    case final num n:
      return canonicalNumber(n);
    default:
      return v;
  }
}

/// [fields] with their keys in the order RFC 8785 writes them: by UTF-16
/// code unit, as [String.compareTo] compares. Already in order, it is
/// [fields] itself.
Map<String, Object?> _sortedByKey(Map<String, Object?> fields) {
  final keys = fields.keys.toList();
  for (var i = 1; i < keys.length; i++) {
    if (keys[i - 1].compareTo(keys[i]) > 0) {
      return _heldInKeyOrder([
        for (final MapEntry(:key, :value) in fields.entries) (key, value),
      ]);
    }
  }
  return fields;
}

/// [fields], whose keys are all different, held in a map no one else holds,
/// with its keys sorted, behind a view that refuses changes. Each key is
/// hashed once: a sender may have chosen keys whose hashes collide, and
/// then each hashing costs as much as all the keys before it.
Map<String, Object?> _heldInKeyOrder(List<(String, Object?)> fields) =>
    UnmodifiableMapView({
      for (final (key, value) in fields..sort((a, b) => a.$1.compareTo(b.$1)))
        key: value,
    });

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
/// past it `toInt` clamps to the biggest int without saying so. A web
/// build's int is that same double, so there an int is held to the same
/// size.
int? wholeNumber(Object? v) => switch (v) {
      // number-test-ok: this is the reader that decides by value on both platforms.
      final int n when !_intsAreDoubles || n > -twoTo53 && n < twoTo53 => n,
      // number-test-ok: a double is a whole number here only below 2^53.
      final double d
          when d == d.truncateToDouble() && d > -twoTo53 && d < twoTo53 =>
        d.toInt(),
      _ => null,
    };

/// Whether an int is a double, as on a web build, where `0` and `0.0` are
/// one value.
const _intsAreDoubles = identical(0, 0.0);
