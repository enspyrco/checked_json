# checked_json

A JSON object you only get by checking a value. Holding a `JsonObject` means
the value was looked at and found to be a JSON object, so nothing downstream
checks it again. Its fields are read through typed readers that say which
field was wrong and what it should have been.

```dart
import 'package:checked_json/checked_json.dart';

final user = JsonObject.decode('{"name": "Ada", "tags": ["maths"]}');

user.string('name');         // 'Ada'
user.strings('tags');        // ['maths']
user.integerOrNull('born');  // null: absent
user.integer('name');        // throws JsonFieldException: `name` is not an integer
```

Every value a read hands out knows how the read reached it, so a refusal
names the whole path however the code got there:

```dart
final doc = JsonObject.decode('{"meta": {"name": 7}}');
doc.object('meta').string('name');  // `meta.name` is not a string
```

Any JSON value, not only an object, is a `JsonValue`: a sealed type whose six
cases a `switch` must cover, for a function that takes a value already decoded.

## The doors in

The map inside a `JsonObject` is private, so code outside the library cannot
wrap an unchecked value in one. A value becomes one through a door that checks
it:

- `JsonObject.decode(text)` for wire text. A `FormatException` when the text
  is not JSON, is JSON of another kind, has an object that names the same
  key twice, or has an integer past 2^53 - 1 in size, which a web build reads
  inexactly. A number written with a `.` or an exponent is a double and is
  rounded to the nearest one, the same on every platform. One too large for
  a double (`1e400`) is refused, and so is a fraction whose nearest double is
  whole (`2.0000000000000001`, `1e-400`), which an integer read would
  otherwise take; that also refuses `1.0000000000000001` in a double field.

  An API that writes a 64-bit id as a number, as GitHub does for a webhook
  delivery, can't be read exactly as a number on the web, so name the field
  and it comes back as a string of its digits, at any depth and whatever its
  size:

  ```dart
  final deliveries = decodeJsonRefusingDuplicateKeysAndUnsafeIntegers(
    text,
    integerFieldsAsStrings: {'id'},
  );
  // [{'id': '3856380378147192832', ...}] on the VM and on the web
  ```
- `JsonObject.parse(value)` for a value that is already decoded. Null when it
  is not a JSON object. A duplicate's value is already gone from a decoded
  value, a big integer already rounded on the web, and a fraction like
  `2.0000000000000001` already read as 2, so for wire text of
  any kind decode it with
  `decodeJsonRefusingDuplicateKeysAndUnsafeIntegers(text)` rather than
  `jsonDecode`.
- `JsonValue.decode(text)` and `JsonValue.parse(value)` are the same two doors
  for a value of any kind. `JsonValue.parse` refuses a value that is not JSON
  (a `DateTime`) with a `JsonFieldException`, and names a field inside by
  position, never by its key. A later read that names a key in code is
  refused by that name.
- `object(k)`, `objects(k)` and `value(k)` for a value nested in another.
- `JsonObject.of(map)` for an object you build yourself, for a `toJson`. It
  copies the map all the way down, and refuses (naming where) any value
  `jsonEncode` couldn't write: a `DateTime`, `NaN`, a key that is not a
  string.
- `MutableJsonObject` for one built up field by field: a map you can write
  to, which checks and copies each value as it is written. `toJsonObject()`
  turns it into a `JsonObject`, and `obj.toMutable()` goes the other way.

## The readers

`string`, `integer`, `number`, `boolean`, `object`, `list`, `strings` and
`objects`. A plain reader requires its field and throws a
`JsonFieldException` naming the field and the shape it wanted. Its `OrNull`
twin takes an absent or null field as null, and still refuses one of the wrong
type. A default for an absent field is the caller's `??`, so the default sits
where it is used. `has(k)` tells a field present with a null value apart from
an absent one, and `raw(k)` gives a field as it was decoded.

A few readers take a decoder's usual next step:

- `parsed(k, Id.parse, WantedPhrase('an id'))` reads a string field through
  a `parse` that returns null or throws for an invalid string, refusing as
  `wanted` what it refuses. Whatever it throws is dropped, since it may carry the string. A
  `parse` that returns a `Future` is an `ArgumentError`, since what it fails
  with would arrive after the read. It replaces the hand-written
  `Id.parse(json.string(k)) ?? (throw ...)`.
- `oneOf(k, Case.values, (c) => c.wireName)` reads the field that names one
  of a fixed set, and its refusal lists every name it could have been.
- `decoded(k, Quote.fromJson)` and `decodedList(k, Quote.fromJson)` decode a
  nested object, or each in a list. The object handed to `fromJson` knows
  where it is, so a refusal inside names its whole path: `quote.text`,
  `quotes[2].text`.
- `decodedFields(read)` reads an object used as a dictionary, whose keys are
  data, and `valueAtKeyFromData(k)` reads one field of it at a key the data
  supplied; see below.

## Any JSON value

`value(k)` gives a field as a `JsonValue`, `valueOrNull(k)` gives null for an
absent or null one, and `JsonValue.decode` reads wire text of any kind into
one. Its cases are `JsonObject`, `JsonList`,
`JsonString`, `JsonNumber`, `JsonBoolean` and `JsonNull`, so a switch over one
is checked whole by the compiler:

```dart
String describe(JsonValue v) => switch (v) {
      JsonObject(:final length) => 'an object of $length',
      JsonList(:final length) => 'a list of $length',
      JsonString(:final value) => 'the text $value',
      JsonNumber(:final value) => 'the number $value',
      JsonBoolean(:final value) => '$value',
      JsonNull() => 'null',
    };
```

A switch over `valueOrNull(k)` names its two cases, a value and null, rather
than ending in `_`, so the compiler still checks it whole and enspyr_lint_rules'
`no_default_on_closed_type` has nothing to report:

```dart
final note = switch (json.valueOrNull('note')) {
  final v? => describe(v),
  null => 'no note',
};
```

Or read it as the kind you expect, refused otherwise: `asString()`,
`asInteger()`, `asNumber()`, `asBoolean()`, `asObject()`, `asList()` and
`asParsed(Id.parse, WantedPhrase('an id'))`. A string that holds JSON is `asDecodedJson()`, whose refusals name the whole path through the string: `req.body.user.id`. A `JsonList` hands out each
element as a `JsonValue` that knows its place (`items[2]`). It is not a Dart
`List`, so an element can't be tested with `is String` by mistake.
`jsonEncode` writes every kind as the JSON it came from, and two values are equal when their contents
are, wherever each was read from.

## Accepting only the fields a decoder reads

`json.strictly((r) => ...)` runs a decoder with a reader that notes every
field it is asked for, then refuses any field that was never asked for. The
fields a decoder accepts are the fields it reads, written once, so the two
can't disagree.

```dart
Change decodeChange(JsonObject json) =>
    json.strictly((r) =>
        switch (r.parsed('case', Case.parse, WantedPhrase('a case'))) {
          Case.edited => Edited(
              text: r.string('text'),
              quote: r.decodedOrNull('quote', Quote.fromJson),
            ),
          Case.deleted => Deleted(),
        });
```

- A field counts as read when it is asked for, even when it is absent, so an
  optional field is accepted. A field read only in some cases is refused in
  the others: `{"case": "deleted", "text": "x"}` is refused above.
- An object with several kinds reads its marker into an enum and switches on
  it, so the compiler refuses to build a decoder that misses a kind.
- Strictness covers one object. A nested one is strict only if its own
  decoder uses `strictly`, as `Quote.fromJson` would.
- An `OrNull` reader takes a field present as null as absent. To refuse an
  explicit null, ask `r.has(k)` first: `r.has('rules') ? r.object('rules') :
  null`.
- The reader closes once its object is checked: a read after that is a
  `StateError`, since it came too late to count.

## Refusals are safe to log

A refusal names only what the decoding code wrote, never what the sender
wrote. A `JsonFieldException` names a field the decoder asked for
(`quote.text`), a list position (`quotes[2]`), or, inside a value no decoder
read by name, a field's position among its object's fields, sorted by key
(`{1}[0]`). A
name of anything but letters, digits, `_`, `-` and `$` is written quoted
(`""`, `"a.b"`), with a line break or any other character outside printable
ASCII escaped, so a path is one line and an empty `path` means the value the
read began at. An unread field under `strictly` is counted, not named:
"`quote` is not limited to the fields its decoder reads (1 more)". No
`FormatException` from
checked_json carries the text as its `source`, which `toString` would print,
and text that isn't JSON is refused in checked_json's own words, not the
platform's (a browser's `JSON.parse` quotes the text). A `parse` given to
`parsed` that throws anything, as `int.parse` does or an `ArgumentError`
holding the string would, is refused the same way.

A path is always whole, from where the read began. A refusal your own code
raises is built from the value it was handed, whose `path` already holds the
way there, so it can't leave that out:

```dart
throw JsonFieldException.at(json.path.named('author'), WantedPhrase('an actor id'));
```

The phrase is a `WantedPhrase`, whose text must be a constant: a refusal
repeats nothing the sender wrote, so `WantedPhrase(name)` with a `name` read
from the data is an analyzer warning, as a reader's variable key is. The one
exception is a schema the sender did not write: see "Naming what a schema
declares" below.

There is no other way to make a `FieldPath`, and no code around a read adds to
a refusal's path afterwards, so a path is never left out or written twice.
`e.path` gives the steps, equal by value, for code that groups or tests
refusals by where they are; its `toString` is the path as the message writes
it. A refusal has no other string of its path, so code that once built a new
refusal from an old one's path text no longer compiles, rather than quietly
writing the path twice.

Three things a refusal can still name, because the code handed them over:

- The key passed to a reader, or to `FieldPath.named`. That key is marked
  `@mustBeConst`, so the analyzer warns at `table.number(k)` when `k` is a
  variable, and `dart analyze` fails on a warning. A key the code knows is a
  literal or a `const`; an object used as a dictionary, whose keys are the
  sender's, is read with `decodedFields` or `valueAtKeyFromData`. A helper that takes a key and
  reads it warns too: hand it the value, read where the key is written.
  The name given to `under` is held the same way: `JsonObject.parse(raw)!
  .under('decided')` makes every refusal read from it start `decided.`, for
  a record the code holds inside something it names that is no key on the
  wire.
- The keys of a map passed to `of`, `withFields` or `MutableJsonObject`,
  which are for objects our own code builds (`createdAt is not a JSON
  value`). A value from outside goes through `parse`.
- Whatever a `JsonObject` holds, through its `toString`, which is not a
  refusal: logging an object logs its fields.

## Naming what a schema declares

A value checked against a schema known only at run time (a model's tool
call against the tool's input schema) is best refused in the schema's
terms: "`count` is not an integer from 1 to 10". The schema's names and
listed values are not the sender's text, but a reader's key must be a
constant, so say once, for the whole schema, that the sender wrote none of
it, and its keys and strings come out as `VouchedText`:

```dart
final schema = VouchedJsonValue.notWrittenBySender(entry.value('input'));
for (final (:key, value: spec) in schema.field('properties').fields()) {
  final v = call.vouchedValueOrNull(key);       // refusals name `count`
  final most = spec.fieldOrNull('maximum')?.asVouchedInteger();
  if (v != null && most != null && v.asInteger() > most.value) {
    throw JsonFieldException.at(v.path, WantedPhrase.integerFrom(null, most));
  }
}
```

`vouchedValue(name)` refuses an absent field at its name. `WantedPhrase`
phrases a schema's bounds (`integerFrom`, `numberFrom`, `stringOfCodePoints`,
`listOfItems`, either bound optional) from `VouchedNumber`s and its listed
values (`oneOf`) from `VouchedText`s, so a phrase repeats no number or text
the sender sent: a bound comes from the schema (`asVouchedInteger`) or from
a constant (`VouchedNumber.constant(10)`), never from the call.

checked_json cannot tell who wrote a value, so `notWrittenBySender` is the
caller's claim, made where the author is known: the module that wrote the
schema, or the reader that verified the entry holding it. Never wrap the
call itself, a request body, or anything built from one: every key and
string in it could then reach a refusal, and from there a log. Nothing in
checked_json makes `VouchedText` from data any other way; `decode`, `of`
and `parse` never do.

## Building one object from others

Each of these gives a new `JsonObject`, so no map has to come out to be
spread:

```dart
final streaming = body.withFields({'stream': true});   // fields laid over
final request = JsonObject.merge([common, if (effort != null) effort]);
                                                        // later parts win
final plain = streaming.without({'stream'});            // fields dropped
```

## An object used as a dictionary

When an object's keys are data (a table keyed by address or by sign-in name)
rather than names the code knows, `decodedFields` reads each value by its
position, so a refusal names `prices{3}` and never the sender's key. Each key
comes back beside what was made of its value, with `where` to refuse the key
by if it doesn't parse:

```dart
final prices = {
  for (final (:where, :key, :value)
      in table.decodedFields((v) => v.asNumber()))
    (Model.parse(key) ??
        (throw JsonFieldException.at(where, WantedPhrase('a model')))):
        value,
};
```

Parse the key with a `parse` that returns null for a bad one, as above. One
that throws, as `int.parse` does, carries the key in its exception, and the
key is the sender's.

A position counts fields in the order the object holds them, sorted by key
(below), not the order the sender wrote them, so `{1}` is the second key in
that order. Two keys that parse to the same
thing are the caller's to refuse, by their two positions. Inside `strictly`,
`decodedFields` counts every field as read.

To read one field at a key the data supplied (a name in a path a rule
gives, a reference to another entry), `valueAtKeyFromData(k)` gives it as a
`JsonValue` named by that same position, or null when it is absent:

```dart
final step = object.valueAtKeyFromData(name);    // path `rules{4}`, not the key
if (step == null) throw JsonFieldException.at(object.path, WantedPhrase('the field the rule names'));
```

`jsonEncode` writes a `JsonObject` as it is, so encoding needs no map. A `JsonObject` is
itself a read-only `Map`, so it can be passed where some other package's API
wants one; `asUncheckedMap()` says at that call that what follows reads it
unchecked.

`JsonFieldException` extends `FormatException`: a bad field is a condition
you're meant to catch, not a programming bug. Code that already catches
`FormatException` still catches it.

## What it guarantees, and what it doesn't yet

- **A map is never a `JsonObject`.** `JsonObject` is a final class, so
  `map as JsonObject` throws a `TypeError` and `map is JsonObject` is false,
  even for `jsonDecode` output: the doors (`decode`, `parse`, `of`, a
  reader) are the only way to get one. A `case final JsonObject o` on a
  decoded value never matches; use `JsonObject.parse`.
- **A `JsonObject` is a read-only `Map<String, Object?>`.** `jsonEncode`, a
  map pattern and a test's map matcher read it as one. `obj['k']` compiles
  and is unchecked, so read a field through a reader. `obj['k'] = v` also
  compiles, and throws `UnsupportedError`.
- **Nothing can change a `JsonObject`, all the way down.** Every object
  inside it is a `JsonObject`, and every list inside it refuses changes,
  whether it came from `list(k)`, `raw(k)` or `obj['k']`. `of`, `parse` and
  `withFields` copy what they're given, so the caller's map can go on
  changing without reaching it. `decode` copies nothing: the map it wraps
  was never seen by anyone else.
- **A `JsonObject` holds only the RFC 8785 form, so `jsonEncode` writes
  canonical bytes.** Keys are sorted by UTF-16 code unit, all the way down,
  whatever order they were sent or written in, and a whole double under
  2^53 is held as the int it equals (`1.0` is `1`, `-0.0` is `0`).
  Fractions, whole numbers from 1e21, and strings were already written as
  RFC 8785 writes them. A whole number from 2^53 to 1e21 has no one form
  and is refused: `decode` by its offset, `of` and `parse` by its path. So
  `sha256(utf8.encode(jsonEncode(obj)))` is a hash of the canonical form,
  with no second writer to forget. A string, key or value, holding a lone
  surrogate or a noncharacter is refused, as I-JSON (RFC 7493) requires:
  `utf8.encode` turns a lone surrogate into U+FFFD, so two different
  strings would hash the same. `isInterchangeText(s)` is that rule. For
  text that records something already done (a program's output, a file
  that was read), which must be kept anyway,
  `replaceNonInterchangeCharacters(s)` puts U+FFFD in place of each such
  character; no door but the one below does that for you. Received JSON of
  that kind, where
  the character may be written as an escape the replacement cannot see,
  goes through `JsonObject.decodeReplacingNonInterchangeCharacters(text)`,
  which replaces after escapes are read and refuses all else `decode` does.
- **Two objects are equal when their fields are.** Fields compare in any
  order, all the way down, with `1` equal to `1.0` as in Dart. A
  `JsonObject` never equals a plain map with the same fields. A
  `MutableJsonObject` compares by identity, since it can change after it is
  put in a set.
- **A read hands out a fresh value each time.** `object(k)` wraps the same
  fields with the way it was reached, so two reads of one field are equal but
  not `identical`. Storing a value a read handed out (`of`, `withFields`,
  `MutableJsonObject`) drops that, since one object can sit at many places,
  and an object built from one (`withFields`, `without`, `merge`,
  `toMutable`) starts a new read: only a read hands out a path. `raw(k)`,
  `list(k)` and `obj['k']` give the values as stored, which know no path;
  read through `value(k)` to keep it. So a refusal built around `raw(k)` has
  only the path written into it by hand; read with `value(k)` instead and
  refuse with `JsonFieldException.at(v.path, ...)`, whose path is whole.
- **`parse` matches the map's runtime type.** `jsonDecode` always makes a
  string-keyed map, so its output is fine. A `Map<dynamic, dynamic>`, as YAML
  and Flutter platform channels deliver one, gives null even when every key is
  a string: copy it with `Map<String, Object?>.from` first.
- **Whole numbers are exact only below 2^53 in magnitude.** `integer` reads
  `3` or `3.0` (as some writers spell one, and as a web build reads every
  whole number) but never `3.5`. A double is taken only when its size is
  strictly below 2^53, where it stands for one whole number; 2^53 itself is
  refused, because `9007199254740993.0` decodes to it too. A web build's
  int is such a double, so there an int is held to the same size. A whole
  number from 2^53 to 1e21 never gets into a `JsonObject` at all, int or
  double, VM or web (above).
- **Nested values are not deep-checked up front.** A door checks that the
  value is an object; each field is checked when its reader reads it.
- **Nesting stops at 512 levels.** An object holds at most
  `jsonObjectNestingLimit` objects and lists one inside another, counting
  itself, and every door refuses deeper input with a `FormatException`, as
  `decodeJsonRefusingDuplicateKeysAndUnsafeIntegers` does.
  Without the limit, a 30 KB body nested 5,000 deep would end the program
  with a `StackOverflowError`, here or in `jsonEncode`.
- **A value stops at a million values.** A value stands for at most
  `jsonValueCountLimit` (1,000,000) values, counting itself and every value
  inside at every place it appears, and every door refuses more: `decode`
  at the offset where the count passes it (`more than 1000000 values in
  all`), the others with a `JsonFieldException` at that path (`within
  1000000 values in all`). Text can't say one value twice, but a Dart value
  can hold one list or `JsonObject` at many places: sixty levels that each
  hold the one below twice stand for 2^60 values, which no copy,
  `jsonEncode`, `==` or `hashCode` would finish.
- **An object from outside stops at 512 keys.** `decode`, `parse` and
  `JsonValue.parse` refuse an object of more than `jsonObjectKeyCountLimit`
  keys: `decode` at the first key past it, before `jsonDecode` runs (`an
  object of more than 512 keys`), the others with a `JsonFieldException` at
  the object's path (`an object of at most 512 keys`). Dart's string hash
  is the same in every run and reads a string one code unit at a time, so
  a sender can build hundreds of keys with one identical hash in a fraction
  of a second, and each then costs as much as all the keys before it. Held
  to 512, the worst object costs a few times an ordinary one, however long
  its keys. For text you give `jsonDecode` yourself, run
  `refuseDeepNestingWideObjectsAndTooManyValues(text)` first: it builds no
  map, and takes your own `keyCountLimit`. `JsonObject.of` and
  `MutableJsonObject` take any number of keys, since our own code chose
  them, and so do `merge` and `withFields`: merging objects read from
  outside makes one map of keys their senders chose.

## Licence

Apache-2.0. Copyright 2026 Enspyr Pty Ltd.
