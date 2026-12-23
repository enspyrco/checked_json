# Changelog

## 0.7.7

- **`JsonValue.asDecodedJson()` reads JSON held in a string on that
  string's path.** A refusal from inside it names the whole way there,
  `req.body.user.id`, rather than starting again at `user.id`. Text
  `JsonValue.decode` would refuse is refused at the string's own path,
  saying why and at what offset, with nothing the string holds.
- `raw` and `JsonObject.parse` say how to keep a path: read a field the code
  names with `value` or `valueOrNull`, whose object `parse` hands back as it
  is, path included. A value from `raw` has no path, since its key need not
  be one the code knows.
- `withFields` and `without` still start a new path, and their documentation
  now says why: adding or dropping a key renumbers the fields after it, so
  the old path would point at the wrong field.
- Development only: enspyr_lint_rules ^0.1.0 replaces is_lint_rules.

## 0.7.6

- **An object read from outside names at most `jsonObjectKeyCountLimit`
  (512) keys.** Dart's string hash is the same in every run, so a sender
  can choose keys whose hashes collide, and then each key costs as much as
  all the keys before it: in 0.7.5, 16,000 such keys took `JsonObject.decode`
  9.2 s, against 72 ms for ordinary keys. `decode`, `JsonObject.parse` and
  `JsonValue.parse` now refuse an object of more keys; `JsonObject.of`,
  `MutableJsonObject`, `merge` and `withFields` are not held to it.
- The key count and the value count (`jsonValueCountLimit`) are checked in
  the pass that already checked nesting, before `jsonDecode` builds any map.
  Text past either limit is refused for it even when it is not JSON.
- A plain `decode` hashes each key twice rather than about seven times: once
  in `jsonDecode` and once in the object's own map. A key named twice is found
  by sorting each object's keys when it closes, so it is refused once that
  object has closed, and a refusal inside it can come first. Objects of 512
  keys with one identical hash, which take a fraction of a second to build,
  now cost at most about 5 times as much as ordinary keys to decode, with
  any length of shared beginning up to 100,000 characters. Ordinary objects
  decode about twice as fast as in 0.7.5.
- **`refuseDeepNestingWideObjectsAndTooManyValues(text, {keyCountLimit})`**
  is that pass on its own, for text a caller gives `jsonDecode` directly.
  It throws a `FormatException` at the first object nested too deep, key
  past the caller's limit (512 by default) or value past the value
  limit.

## 0.7.5

- **`JsonObject.decodeReplacingNonInterchangeCharacters(text)`**, and the
  same on `JsonValue`, decode received JSON that records something already
  done (a message a platform delivered, a program's output) and keep it:
  each lone surrogate and noncharacter in a string, key or value, becomes
  U+FFFD, whether the text wrote it plainly or as a `\u` escape, where
  `decode` refuses the whole text. A good surrogate pair written as two
  escapes is kept. Two keys of one object that are the same once replaced
  are refused, with a message saying so, as is everything else `decode`
  refuses: a real duplicate key, an unsafe integer, a number too large or
  from 2^53 to 1e21, nesting or values past the limits. `decode` itself is
  unchanged.

## 0.7.4

- **Refusals can name what a schema declares.** A value checked against a
  schema known only at run time (a model's tool call against a tool's
  input schema) can be refused in the schema's terms: "`count` is not an
  integer from 1 to 10". `VouchedJsonValue.notWrittenBySender(schema)` is
  the caller's claim, once per document, that the sender wrote none of it.
  Its keys and strings then come out as `VouchedText` (`fields()`,
  `elements()`, `asVouchedText()`) and its numbers as `VouchedNumber`
  (`asVouchedInteger()`, `asVouchedNumber()`); `VouchedText.constant` and
  `VouchedNumber.constant` make one in code.
- `vouchedValue(name)` and `vouchedValueOrNull(name)` read a field by a
  `VouchedText` and refuse at that name, an absent field included.
  `FieldPath.vouched(name)` builds the step.
- `WantedPhrase.integerFrom`, `numberFrom`, `stringOfCodePoints` and
  `listOfItems` phrase a schema's bounds from `VouchedNumber`s, either
  optional ("a list of at least 1 item", "a string of exactly 3 code
  points"), and `oneOf` its listed values from `VouchedText`s, quoted.
  Nothing else makes vouched text or numbers from data: `decode`, `of` and
  `parse` never do, so a number or string the sender sent still never
  reaches a refusal.
- **`replaceNonInterchangeCharacters(text)`** puts U+FFFD in place of each
  lone surrogate and noncharacter, one for each even when it takes two
  code units, so the result always passes `isInterchangeText`. Text with
  nothing to replace comes back as it is. It is for text that records
  something already done (a program's output, a file that was read, a
  response), which must be kept even where it cannot be stored as it is.
  No door calls it: `decode`, `of`, `parse` and the rest still refuse such
  text, so replacing is the caller's choice, made by name.
- **`isInterchangeText(s)` is exported**, the rule every door holds a
  string to. It and the replacement find a refused character through one
  scanner, so the two cannot disagree.
- Development only: is_lint_rules ^0.1.10.

## 0.7.2

- **`valueAtKeyFromData(k)`** reads the field at a key the data supplied
  (a name in a path a rule gives, a reference to another entry) as a
  `JsonValue` whose path names it by position (`{n}`, counted as
  `decodedFields` counts), so a refusal never repeats the key. Null when the
  key is absent. Until now such a read went through `value(k)`, which the
  analyzer warns on and whose refusals name the key, or through
  `decodedFields` filtered by key, which builds every field. Inside
  `strictly`, it counts the one field it read.

## 0.7.1

- **`parse` counts a field's position in sorted order**, as `decodedFields`
  and `FieldPath.position` do. 0.7.0 numbered a refusal from `parse` (and
  `JsonValue.parse`) in the order the sender wrote the keys, so the same
  field could be `{2}` there and `{0}` from `decodedFields`. Now `{n}`
  names one field however the keys were sent.
- Every copying door (`of`, `parse`, `withFields`, `MutableJsonObject`)
  walks fields in sorted order, so where a copy past
  `jsonValueCountLimit` is refused depends on the value, not on the order
  its keys were added.

## 0.7.0

Breaking. A `JsonObject` holds only the RFC 8785 (JSON Canonicalization
Scheme) form of its fields, so plain `jsonEncode` writes the canonical bytes:
`sha256(utf8.encode(jsonEncode(obj)))` is a hash of the canonical form, with
no second writer to forget. It also carries the changes once planned as
0.6.1, which never shipped, listed after these.

- **Keys are sorted by UTF-16 code unit** (as `String.compareTo` compares,
  and as RFC 8785 section 3.2.3 sorts), all the way down, by every door:
  `of`, `parse`, `decode`, `withFields`, `merge` and `MutableJsonObject`.
  Field order was kept until now, and documented, so code or a test that
  reads `keys`, `entries` or `jsonEncode`'s text in the order it wrote them
  sees the sorted order instead. `==` already ignored order.
- **`decodedFields` counts positions in that sorted order**, so `{1}` is
  the second key by sort, not the second the sender wrote. It still never
  repeats a key, and it is now the same for the same keys however they
  were sent.
- **A whole double under 2^53 is held as the int it equals**: `1.0` is `1`,
  `-0.0` is `0`, so `jsonEncode` writes no `.0`. `number` and `asNumber`
  return `num` as before; code that tested `is double` on a stored `2.0`
  now sees an `int`.
- **A whole number from 2^53 to 1e21 in size is refused**, int or double,
  on the VM and the web alike: `decode` with a `FormatException` at its
  offset (`a whole number from 2^53 to 1e21 in size`), `of` and `parse` with
  a `JsonFieldException` at its path. A double there stands for its
  neighbours (`9007199254740993.0` decoded as 2^53, silently), and
  `jsonEncode` writes it with a `.0` RFC 8785 leaves off. On the VM an int
  your code built past 2^53 (a nanosecond timestamp, a 64-bit id) was
  accepted until now and is refused: send it as a string. Fractions, and
  whole numbers from 1e21 (`1e+21`, `1e+300`), are kept as they were;
  `jsonEncode` already writes them as RFC 8785 does.
- **A string, key or value, holding a lone surrogate or a noncharacter is
  refused**, by every door, as I-JSON (RFC 7493 section 2.1) requires and
  RFC 8785 builds on. A lone surrogate is half of a UTF-16 pair with no
  other half (`"\uDEAD"`), which `utf8.encode` turns into U+FFFD, so it
  and `"\uFFFD"` would hash the same. A noncharacter is one of U+FDD0 to
  U+FDEF, or the last two code points of any plane (U+FFFE, U+FFFF, up to
  U+10FFFF). `decode`, and `decodeJsonRefusingDuplicateKeysAndUnsafeIntegers`
  for JSON of any kind, refuse with a `FormatException` at the string's
  opening quote, escaped or written plainly; `of`, `parse`, `withFields` and
  `MutableJsonObject` with a `JsonFieldException` at the field's path, a
  key as `a field named in text with no lone surrogate or noncharacter`.
  Otherwise strings needed no change: `jsonEncode` already escapes as
  RFC 8785 does.
- **The phrase saying what a value should have been is a `WantedPhrase`**,
  in `parsed`, `parsedOrNull`, `asParsed` and `JsonFieldException.at`:
  `json.parsed('case', Case.parse, WantedPhrase('a case'))`. Its
  constructor's text is `@mustBeConst`, so a phrase built from the data
  (`WantedPhrase(name)`, `WantedPhrase('a $kind')`, or the constructor torn
  off) is an analyzer warning, as a reader's variable key is. A refusal
  repeats nothing the sender wrote, and until now its phrase was the one
  part a plain `String` let through. Wrap each phrase: a `String` passed
  there no longer compiles. A phrase used in several places can be a named
  constant, `static const wanted = WantedPhrase('a case')`.
  `JsonFieldException.wanted` is still the `String`.
- **A value stands for at most `jsonValueCountLimit` (1,000,000) values**,
  counting itself and every value inside at every place it appears
  (`{"a": [1, 2]}` is 4). A Dart value can hold one list or `JsonObject` at
  many places, and the depth limit doesn't bound that: sixty levels that
  each hold the one below twice stand for 2^60 values, and `parse`, `of`,
  `jsonEncode`, `==` and `hashCode` would each walk all of them. Every door
  now refuses past the limit: `decode` and
  `decodeJsonRefusingDuplicateKeysAndUnsafeIntegers` with a
  `FormatException` at the offset where the count passes it (`more than
  1000000 values in all`); `of`, `parse`, `JsonValue.parse`, `withFields`
  and `MutableJsonObject` with a `JsonFieldException` at that path (`within
  1000000 values in all`), and `merge` and `toJsonObject` at the root. A
  copy stops where the count passes the limit, so it does no more than a
  million values' work, and a `JsonObject` kept as it is counts as the
  values it stands for. Decoded text over a million values, about 2 MB of
  `0,` or more, was accepted until now and is refused.
- **A note on 0.6.0's advice** to delete hand-written path prefixes: that
  holds where the value came from a read (`object`, `objects`, `value`, an
  `as` reader). Around `raw(k)` the prefix was the only record of the path,
  so read with `value(k)` and refuse with `JsonFieldException.at(v.path,
  ...)` rather than deleting it.

### Carried from 0.6.1: `under(name)`, and a reader's key must be a constant

- `under(name)` on any `JsonValue` (a `JsonObject` stays one): the same
  value with a name the code knows in front of its path, for a record held
  inside something the code names that is no key on the wire. Every
  refusal read from it starts with that name: `decided.decision.path`. The
  name is `@mustBeConst`, as a reader's key is. `FieldPath` still has no
  public constructor: a path still comes only from a value.

- A reader's key, and `FieldPath.named`'s name, is `@mustBeConst` (from
  package:meta, now a dependency). A refusal prints that key in its path,
  so a variable holding a key the sender wrote would put the sender's text in
  the refusal. The analyzer now warns where the key is not a constant:
  `non_const_argument_for_const_parameter`. `has` and `raw`, which refuse
  nothing, are unchanged. The `wanted` phrases are constants too, through
  `WantedPhrase`, above.
- **This can turn a dependent's `dart analyze` red** without a change on its
  side, since `dart analyze` fails on a warning. Two kinds of code warn:
  - A dictionary read by the sender's keys, `for (final k in o.keys) o.string(k)`.
    Read it with `decodedFields`, which names a field by its position.
  - A helper that takes a key and reads it,
    `T read(JsonObject j, String k) => j.string(k)`. Hand it the value
    instead (`read(j.value('name'))`), or read where the key is written.
  Both rewrites work on 0.6.0 too, so they can land before this does.

## 0.6.0

Breaking. It also carries the refusal changes once planned as 0.5.1, listed
after these.

- A refusal names the whole path, however the code reached the field. Every
  value a read hands out (`object`, `objects`, `value`, a `JsonValue`'s `as`
  readers, a `JsonList` element) knows how the read reached it, so
  `json.object('meta').string('name')` refuses as `meta.name`, where it used
  to say `name`. Code that put the path in front of a refusal by hand, by
  catching it and building a new one from `e.field`, no longer compiles
  (below): delete it.
- `JsonFieldException.field` is removed. `e.path` is the `FieldPath`, and
  `'${e.path}'` is the string `field` was. With no string of the path to
  hand, code that rebuilt a refusal from an old one's path fails to compile
  rather than writing the path twice.
- `JsonFieldException(String field, String wanted)` is removed. Build one with
  `JsonFieldException.at(FieldPath, wanted)`, from the path of the value
  being read: `JsonFieldException.at(json.path.named('author'), 'an actor
  id')`. The common `T.parse(json.string(k)) ?? (throw JsonFieldException(k,
  w))` is `json.parsed(k, T.parse, w)`.
- `FieldPath`, public: `named`, `element` and `position`, equal by its steps.
  One comes only from a value's `path`, never from nothing, so it can't leave
  out the way the read came. `JsonFieldException.path` gives a refusal's.
- `decoded` and `decodedList` no longer catch a refusal and put a path in
  front: the object they hand `fromJson` already knows where it is. A
  refusal from building another object inside `fromJson` (`JsonObject.of`
  with a `DateTime`) is no longer placed under the field being decoded.
- `JsonValue`, sealed, for any decoded JSON value: `JsonObject` (now one of
  its cases), `JsonList`, `JsonString`, `JsonNumber`, `JsonBoolean`,
  `JsonNull`. Doors: `JsonValue.decode(text)`, refusing what
  `JsonObject.decode` refuses, and `JsonValue.parse(value)`, which refuses a
  value that is not JSON rather than returning null. Readers: `asString`,
  `asInteger`, `asNumber`, `asBoolean`, `asObject`, `asList`, `asParsed`.
  `jsonEncode` writes each as the JSON it came from. `JsonList` is an
  `Iterable<JsonValue>`, not a `List`.
- `value(k)` and `valueOrNull(k)` read a field as a `JsonValue`.
- `decodedFields(read)` reads an object used as a dictionary by position:
  a refusal names `table{3}.name`, never the sender's key, and each key comes
  back beside its value with the `FieldPath` to refuse it by.
- An object a read hands out is a fresh wrapper of the same fields, equal to
  the stored one but not `identical`. Storing one drops its path, and an
  object built from one (`withFields`, `without`, `merge`, `toMutable`)
  starts a new read: only a read hands out a path.
- `decodeJsonRefusingDuplicateKeysAndUnsafeIntegers` refuses a number too
  large for a double (`1e400`), with its offset, where it used to return
  infinity; `JsonObject.decode` refused one without an offset.
- `strings(k)` and `objects(k)` refuse the element that is wrong by its
  place, `` `tags[3]` is not a string ``, where they refused the whole list.
- `string`, `integer`, `number`, `boolean`, `object` and `parsed` read through
  the `as` readers, so each rule for a kind of value lives in one place.
- A refusal of the value a read began at says "the value is not …", where it
  said "the object is not …".

### Refusals no longer repeat what the sender wrote

- Until now, `strictly`
  named an unread field by its key; a key named twice was quoted; `parse`
  named a nested field by the sender's keys; every refusal of wire text,
  `jsonDecode`'s own included, carried the whole text as its `source`, which
  `toString` prints; and on a web build, text that isn't JSON was refused in
  the browser's words, which quote it.
  - `strictly` counts unread fields and names the object holding them
    (`quote`, or empty for the outermost), never their keys.
  - `parse` names a field by position (`{1}[0]{0}`). `of`, `withFields` and
    `MutableJsonObject`, for objects our own code builds, still name keys;
    an empty one is written `""`.
  - No `FormatException` from checked_json has a `source`, and text that
    isn't JSON is refused as "not JSON text". An offset still says where.
  - `parsed` and `asParsed` refuse a value their `parse` throws anything on
    (a `FormatException` as `int.parse` throws, an `ArgumentError`, a
    `StateError`, a stack trace it wrote) instead of letting it through,
    since any of them can carry the value. A bug inside `parse` is refused
    the same way.
  - A reader still names the key it is given, so a dictionary read
    (`table.number(k)` over the sender's keys) can name a sender's key. The
    README says how to read one without.
  - A refusal's path may now be empty, meaning the value the read
    began at, and only that: a name of anything but letters, digits, `_`,
    `-` and `$` is written quoted (`""`, `"a.b"`), with a line break or any other
    character outside printable ASCII escaped, so a path reads one way and
    cannot rewrite a log line.
- `JsonObject.decode` refuses a number too large for a double (`1e400`),
  which `jsonDecode` reads as infinity. `of` and `parse` already refused one,
  and `jsonEncode` cannot write it.
- `JsonObject.decode`, `JsonValue.decode` and
  `decodeJsonRefusingDuplicateKeysAndUnsafeIntegers` refuse a number written
  as a fraction whose nearest double is whole: `2.0000000000000001` (2),
  `9007199254740990.6` (2^53 - 1) and `1e-400` (0), which every integer
  reader would otherwise take as whole. The decoder doesn't know which fields
  are doubles, so a double field loses the few such values too:
  `1.0000000000000001` is refused, while `1.1000000000000001`, whose double
  is not whole, is still read. Text written whole (`2.0`, `1.5e1`, `0e-5`)
  is read as before.
- On a web build, `wholeNumber`, `integer` and `asInteger` refuse a whole
  number at or past 2^53 in size (`9007199254740993e0`, `1e20`), as the VM
  does for decoded text. A web build reads every whole number as an int, so the size limit
  that applied to a double never ran there, and `9007199254740993e0` was
  read as 2^53. On the VM an int is exact, so one built in code past 2^53
  is still read; on the web it is refused, as the double it is.
- `asParsed` and `parsed` refuse a `parse` that returns a `Future` with an
  `ArgumentError`, whatever the string, and drop the Future's own failure:
  what it fails with would arrive after the read returned, past the refusal
  that keeps the value out of it.
- On a web build, text nested past 512 levels is refused before
  `jsonDecode` runs. The browser's `jsonDecode` builds nested lists by
  recursion and ran out of stack before the depth check was reached.

## 0.5.0

- New `JsonObject.strictly`: it runs a decoder with a `RecordingJsonReader`
  that notes every field it is asked for, then refuses any field that was
  never asked for, with a `JsonFieldException` naming it. A strict decoder no
  longer names its fields twice, once to read them and once in a list of
  allowed keys that nothing checks against the reads. An object with several
  kinds reads its marker into an enum and switches on it. The reader closes
  once its object is checked, and a later read is a `StateError`.
- New readers on `JsonObject` and `RecordingJsonReader` alike: `parsed` and
  `parsedOrNull` (a string field through a `parse`), `oneOf` (one of a fixed
  set, refused with every name it could have been), and `decoded`,
  `decodedOrNull` and `decodedList` (a nested object through its `fromJson`,
  a refusal inside naming its whole path, `quote.text`).
- The typed readers are written once and shared by `JsonObject` and
  `RecordingJsonReader`, so the two read a field the same way.

## 0.4.2

- `decodeJsonRefusingDuplicateKeysAndUnsafeIntegers` now refuses objects
  and lists nested more than `jsonObjectNestingLimit` (512) deep, with a
  `FormatException`, as `JsonObject.decode` does. 0.4.1 put the limit on
  every way into a `JsonObject` but not on this function, so code that
  decoded with it and walked the result itself could still be ended by a
  `StackOverflowError`. A test now holds that the function and
  `JsonObject.decode` refuse the same inputs.

## 0.4.1

- Fixes a 0.4.0 regression: `JsonObject.decode` and `JsonObject.parse` ran
  out of stack on deeply nested JSON (a `StackOverflowError` at 5,000
  levels, a 30 KB body), which `on FormatException` does not catch. A
  `JsonObject` now holds at most `jsonObjectNestingLimit` (512) objects and
  lists one inside another, counting itself. Anything deeper is refused at
  every door: a `FormatException` from `decode`, and a
  `JsonFieldException` naming where it is from `of`, `parse`, `withFields`
  and `MutableJsonObject`. This holds for objects nested one `of` at a time
  too, so `jsonEncode`, `==` and a recursive `fromJson` never meet one
  deeper than the limit. `jsonEncode` itself runs out of stack between
  1,000 and 5,000 levels.

## 0.4.0

- **Breaking:** nothing can change a `JsonObject`, all the way down. Every
  object inside one is a `JsonObject` and every list inside refuses changes,
  whichever reader or `raw` it comes out of; `strings` and `objects` give
  lists that refuse changes too.
- **Breaking:** `JsonObject.of` copies its map all the way down, so it is no
  longer `const`: drop the `const` from `const JsonObject.of(...)`.
  `JsonObject.empty` is still a constant. `of`, `parse` and `withFields`
  refuse a value `jsonEncode` couldn't write (a `DateTime`, `NaN`, a key
  that is not a string) with a `JsonFieldException` naming where it is.
- **Breaking:** `frozen()`, `deepFrozen()` and `JsonObject.unmodifiable` are
  gone, since every `JsonObject` is already what they made: drop the call.
- New `integerFieldsAsStrings` on `JsonObject.decode` and
  `decodeJsonRefusingDuplicateKeysAndUnsafeIntegers`. A field named there,
  at any depth, whose value is written as an integer comes back as a string
  of exactly its digits, whatever its size and on every platform. This is
  for an id an API writes as a 64-bit number, such as a GitHub webhook
  delivery id, which a web build would round and the integer check would
  otherwise refuse. Such a field is a string even when it is small.
- New `MutableJsonObject`, a map you can write to for building one field by
  field. It checks and copies each value as it is written, so a bad value
  fails at the line that wrote it. `toJsonObject()` turns it into a
  `JsonObject`, and `JsonObject.toMutable()` goes the other way. It is not a
  `JsonObject`, and compares by identity.
- **Breaking:** `JsonObject` is a final class that is a read-only
  `Map<String, Object?>`, no longer an extension type. A map is never a
  `JsonObject` at runtime: `map as JsonObject` throws a `TypeError` and
  `map is JsonObject` is false, so only the doors make one. Code that cast
  or type-tested a decoded map against `JsonObject` changes behaviour;
  `JsonObject.parse` is the door for that. `jsonEncode` and map patterns
  read a `JsonObject` as before.
- `obj['k']` compiles again, and is unchecked; `obj['k'] = v` compiles and
  throws `UnsupportedError`.
- Two `JsonObject`s are equal when their fields are equal, in any order and
  all the way down, with a hash to match. A `JsonObject` never equals a
  plain map.

## 0.3.0

- **Breaking:** `JsonObject.decode` refuses text in which an object, at any
  depth, names the same key twice. `jsonDecode` keeps the last value and drops
  the other without a word; this is now a `FormatException`
  (`duplicate key "k"`, its `offset` at the second key). Keys are compared
  once unescaped, so a plain `a` and its `\u` escape collide. The same key in
  two different objects is fine. Values decode exactly as `jsonDecode`
  decodes them, on the VM and on the web.
- **Breaking:** `JsonObject.decode` refuses an integer, written without a
  fraction or exponent, whose size is past 2^53 - 1. A web build reads one as
  the nearest double, so `9007199254740993` decoded one less there than on
  the VM. Write a number that size as a string to keep every digit. One
  written with a `.` or exponent is a double, rounded to the nearest one
  (`9007199254740993.0` is `9007199254740992.0`) the same everywhere, and
  passes.
- Add `decodeJsonRefusingDuplicateKeysAndUnsafeIntegers(text)`: both
  refusals for wire text of any JSON kind. Replace `JsonObject.parse(jsonDecode(text))`, and a
  `jsonDecode` of a list of objects, with it, since `JsonObject.parse` gets a
  value whose duplicate is already gone.

## 0.2.1

- Add `deepFrozen()`: a copy all the way down that refuses changes. Every
  nested object and list is copied and made unmodifiable, field and list
  order are kept (so `jsonEncode` writes the same bytes), and a nested map
  comes back as a `Map<String, Object?>`. A value `jsonEncode` cannot write
  as it is (a key that is not a string, a `Set`, a `DateTime`, `NaN`) is a
  `JsonFieldException` whose `field` is its path, such as `a.b[2]`. A key is
  never turned into a string.
- `frozen()` and `JsonObject.unmodifiable` are unchanged and stay shallow.

## 0.2.0

- **Breaking:** `JsonObject` no longer implements `Map<String, Object?>`, so
  `obj['k']` and `obj['k'] = v` do not compile. To migrate:

  | 0.1.x | 0.2.0 |
  |---|---|
  | `obj['k']` | a typed reader (`obj.string('k')`, ...), or `obj.raw('k')` for a value read with a pattern or passed on |
  | `JsonObject.of({...obj, 'k': v})` | `obj.withFields({'k': v})` |
  | `JsonObject.of({...a, ...b})` | `JsonObject.merge([a, b])` |
  | `JsonObject.of({...obj}..remove('k'))` | `obj.without({'k'})` |
  | `obj.keys`, `obj.entries` | `obj.keys`, with a reader for each value |
  | `obj.containsKey(k)` | `obj.has(k)` |
  | `JsonObject.unmodifiable(obj)` | `obj.frozen()` |
  | `obj` passed to a parameter declared as a `Map` | `obj.asUncheckedMap()` |
  | `jsonEncode(obj)` | unchanged: it writes a `JsonObject` as it is |

- Add `withFields`, `JsonObject.merge` and `without`, which each make a new
  object from others, and `keys`.
- Add `frozen()`, a copy that refuses changes. Shallow: nested objects and
  lists are shared.
- Add `asUncheckedMap()`, a read-only map view for a parameter declared as a
  `Map`.
- `JsonObject` implements `Object`, so it is never null and an extension on
  `T extends Object` applies to it. (Without `implements Map`, it would
  otherwise be only an `Object?`.)

## 0.1.0

- Add `JsonObject`, an extension type over `Map<String, Object?>` that can
  only be made from raw data through a door that checks it
  (`JsonObject.decode`, `JsonObject.parse`), with typed readers (`string`,
  `integer`, `number`, `boolean`, `object`, `list`, `strings`, `objects`,
  each with an `OrNull` twin) plus `has` and `raw`.
- Add `JsonFieldException`, the `FormatException` a reader throws naming the
  field that is absent or the wrong shape, and the shape it wanted.
- Add `wholeNumber`, which reads `3` or `3.0` as an `int` and refuses
  fractions and doubles of 2^53 or more in size.
- Licensed Apache-2.0.
