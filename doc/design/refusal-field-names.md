# Refusals that name only what code wrote, and a JsonValue to read data by

## As built in 0.6.0

Nick, 3 Dec: everything ships in one 0.6.0 (0.5.1 folded in, nothing waits),
since nothing uses the live system yet. The build departs from the round-3
note below where the round-3 strikes and a spike showed it had to:

- **The cursor (round 3, open item 1).** A value carries no path while
  stored; every value a read hands out is a fresh wrapper carrying the route
  it was reached by. `object('meta').string('name')` refuses as `meta.name`.
  Storing a handed-out value drops its route. Measured on a spike against 26
  dependents' suites: the only change was flight_rules' hand-written prefixer
  writing the path twice.
- **One kind of path.** Section 1's "refuse with the empty path, and the walk
  prefixes" is gone: every path is whole from where the read began, nothing
  prefixes afterwards, and `decoded` no longer catches. `FieldPath` has no
  public `root`; one comes only from a value's `path`, so a caller's refusal
  can't leave the route out. A spike that kept both kinds (relative and
  whole) is where the double-prefix came from.
- **`decodedFields` (round 3, item 2).** `read` gets the value only, never the
  key; the result is `(where, key, value)` records, so the caller builds its
  own typed map and refuses a bad key by `where` (`table{3}`). Not a
  `Map<String, T>`.
- **`JsonValue.parse` refuses** a non-JSON value (item 3) and says it is not a
  wire door. **`{3}` is documented** as a coordinate in the decoded text
  (item 4).
- **`JsonList`** is an `Iterable<JsonValue>` over stored elements, minting
  each on access (the least-sure note below), not a `List`.
- An empty path reads "the value is not …".
- **`parsed` and `asParsed` drop anything `parse` throws,** not only a
  `FormatException`: an `ArgumentError.value`, a `StateError` or a stack
  trace `parse` wrote can carry the string as well. A bug inside `parse` is
  refused as a value that is not `wanted`; that cost is accepted. The
  section-1 line below saying "throws a `FormatException`" predates this.

Design note for checked_json 0.6.0. Round 3 of the design temper: rounds 1 and
2 (`TEMPER.md`, RECAST 4 of 4 each time) are folded in, with Nick's decisions of
3 Dec (of keeps key names; a breaking 0.6.0 is fine; task 25's JsonValue joins
this design). It follows https://github.com/enspyrco/checked_json/pull/14
(0.5.1, held), which stops every refusal checked_json builds from raw text.

## The producer

**The harm:** a refusal (`JsonFieldException`: `field`, `wanted`, message)
carries a string the sender chose. That's sender identity in logs, error
grouping, labels and traces, and at worst a key that is itself a secret (a
credential file read as a dictionary). Log injection is closed by 0.5.1's
quoting.

**The trigger** is outside: a sender writes an unexpected key.

**The producer is ours:** a read takes a field name as `String`, so reading a
value means handing over its key, and the key is copied into the refusal.

**Where it actually happens** (every non-test typed-reader call with a variable
key across the intersyntactic workspace, read one by one on 3 Dec): three
dictionary reads over data keys, which are docking_station's
`byAddress.object(key)`, airlock's `model_driver_routing` table, and
teams_module's `{for (final k in e.keys) k: e.string(k)}`. The other ~14 are
helpers handed a literal by their caller (`jid(String field)`,
`_parse(json, 'from', …)`), which carry no data. The 1,027 literal-key reads
carry no data either.

## The invariant, with its stated exceptions

A refusal checked_json builds contains no string that came from decoded data:
every name in its path is one the code passed as a field name, and everything
reached through data is a position. **Two exceptions, stated rather than
hidden:**

1. **`of`, `withFields`, `MutableJsonObject` name the keys of the map they're
   given.** Nick's decision of 3 Dec: their refusals keep
   `` `createdAt` is not a JSON value ``, the diagnostic a broken `toJson` needs.
   A wire map passed to `of` (`JsonObject.of(jsonDecode(body))`) leaks its keys.
   Owner: Nick, accepted. Mitigation: `of`'s docs send outside data to
   `JsonObject.decode`, `JsonValue.decode` or `parse`, and the planned
   `use_json_object` lint (intersyntactic issue 802) stops code holding a decoded
   `Map`. Returning `JsonValue` from a decoder is **not** a mitigation, since a
   `JsonObject` is a `Map`.
2. **Strings the caller passes as code.** A name (`json.string(k)`,
   `FieldPath.named(k)`) or a `wanted` phrase is copied as given. Dart has no type
   for a compile-time literal, so checked_json can't tell a datum from a literal
   there. The design removes every reason to pass a datum (below) and lints none
   of it: a lint on non-literal names fires mostly on the ~14 literal-passing
   helpers, which teaches people to suppress it on exactly the lines that matter.

## The design

### 1. `JsonValue`: values are pure data

A sealed type for any decoded JSON value (TEL's ask: a function can take "an
already-decoded value", and passing it text won't compile).

```dart
sealed class JsonValue { ... }            // json_object.dart's library
final class JsonString  implements JsonValue { final String value; }
final class JsonNumber  implements JsonValue { final num value; }   // finite
final class JsonBoolean implements JsonValue { final bool value; }
final class JsonNull    implements JsonValue { }
final class JsonList    implements JsonValue { ... }                // read-only
final class JsonObject extends UnmodifiableMapBase<String, Object?>
    with _JsonFieldReaders implements JsonValue { ... }
```

- `JsonObject` stays a read-only `Map` and becomes one case. Storage doesn't
  change. A `JsonValue` for a scalar or list is made when one is asked for.
- **A value carries no path.** It's data, reachable by many walks; the same
  `JsonObject` is `author` from one parent and `{2}` from another. Value readers
  (`asString()`, `asInteger()`, `asNumber()`, `asBoolean()`, `asObject()`,
  `asList()`, `asParsed(X.parse, wanted)`) refuse with the empty path, and the
  walk that reached the value prefixes where it is, as `decoded` and
  `decodedList` already do. An empty-path refusal reads "the value is not …".
- `asParsed` follows 0.5.1's `parsed` contract: a `parse` that returns null or
  throws a `FormatException` is refused with `wanted`; the parser's own
  exception, which may carry the value, is never passed on.
- Doors in: `JsonValue.decode(text)` (refusing exactly what `JsonObject.decode`
  refuses, any kind of value) and `JsonValue.parse(Object?)`, which returns
  `JsonNull` for a null input and Dart null only for something that isn't JSON
  (a `DateTime`). `decodeJsonRefusingDuplicateKeysAndUnsafeIntegers` keeps
  returning `Object?`; its 18 callers don't migrate.

### 2. The walk carries the path: `decodedFields`

The dictionary read, for the three sites above:

```dart
Map<String, T> decodedFields<T>(T Function(String key, JsonValue value) read)
```

`read` runs once per field, in order. A `JsonFieldException` it throws is
prefixed with that field's position, so

```dart
table.decodedFields((key, v) => v.asObject().string('name'))
```

refuses as `` `{3}.name` is not a string ``. Both the position and the inner name
survive, because the walk adds the position and the code adds the name. The key
is handed to `read` for building the result (airlock parses it as a sign-in
name), and the refusal never holds it unless `read` names it, which is
exception 2 above. A list form, `decodedEach`, already exists as `decodedList`.

`{3}` is the field's position as decoded. It's the honest identity of a
data-keyed field: the caller has the key and the decoded text in hand if it
needs to map it back.

### 3. `FieldPath`, public; the `String` constructor removed

```dart
final class FieldPath {
  static const root = ...;
  FieldPath named(String name);    // a field the code names
  FieldPath element(int index);    // a list element
  FieldPath position(int index);   // a field of a data-keyed object
}
JsonFieldException.at(FieldPath where, String wanted)
```

- `JsonFieldException(String field, String wanted)` is **removed in 0.6.0**.
  Its callers in annotation_shapes, conversation_vocabulary, deploy_test_module
  and document_part_vocabulary move to `.at(...)`. annotation_shapes'
  `'inputs.$key'` becomes `json.object('inputs').decodedFields(...)`, which
  refuses as `inputs{3}`.
- `field` stays the rendered `String`. Add `path` (the `FieldPath`) for code
  that groups, labels or tests on structure.

## Rollout

0.5.1 (PR 14) first, as decided. Then 0.6.0: `JsonValue`, `decodedFields`, the
public `FieldPath`, and the `String` constructor removed. That starts a new wave
once the 0.5 wave has landed. The migration list is explicit: four packages that
build refusals, and three dictionary-read sites.

## Least sure of

- Whether `decodedFields` returning a `Map` is the right shape for the airlock
  case, which builds a map keyed by a parsed key type, not by `String`.
- Whether `JsonList` should hold `JsonValue`s or expose them on demand.
