# TEMPER.md — refusal field names

**Overall verdict after the 3-round cap:** UN-TEMPERED (provisional). No round passed a clean strike from at least two families. Round 1: RECAST 4/4. Round 2: RECAST 4/4. Round 3: Maxwell SOUND; Noether, Carnot and Tesla RECAST. No family ever voted DISSOLVE, so the shape stands and the remaining work is the open items below.

## Final state (after round 3)

**Converged and buildable (no family objects in round 3):**
- the public `FieldPath` and `JsonFieldException.at(FieldPath, wanted)`, with the `String` constructor removed in 0.6.0;
- a sealed `JsonValue` with `JsonObject` as a case, storage unchanged, values as pure data (TEL's ask);
- `decodeJsonRefusingDuplicateKeysAndUnsafeIntegers` keeps returning `Object?`;
- `asParsed` follows `parsed`'s exception contract;
- `of` / `withFields` / `MutableJsonObject` naming keys: Nick's named tradeoff (owner Nick, 3 Dec). Every family re-raised it every round, and it stays a tradeoff.

**Open, raised in round 3:**
1. **Nested paths through pathless values** (Tesla). `v.asObject().object('meta').string('name')` loses `meta`, because `object()` returns shared data and its frame is gone before the leaf throws. Options: a per-walk cursor or view returned by `object` / `asObject` (Tesla), or accept that only `decoded*` walks keep context, as today. **This is the real unknown.**
2. **The shape of `decodedFields`** (Carnot, Noether, Tesla). It must not give the throwing callback the key, and it must not force `Map<String, T>`. Converging shape: the callback gets only the value, and the walk returns `(position, key, value)` triples, so a caller builds its own typed map and refuses a bad key as `.at(FieldPath.root.position(i), …)` without naming it.
3. **`JsonValue.parse` returns null for non-JSON** (Noether, Tesla). Fix: throw, so there's no sentinel beside `JsonNull`. Also, recommend `decode` rather than `parse(jsonDecode(…))` as the wire door, since `jsonDecode` has already collapsed duplicate keys and coerced unsafe integers (Tesla).
4. **`{3}` is a coordinate in the decoded text, not a stable identity** (Noether, Tesla). Document it beside the example.
5. **`wanted` and code-named readers are residuals with no lint** (Noether). Already stated as exception 2; restate it next to the invariant's first sentence.
6. **`decodedFields` prefixes every refusal its callback throws,** including one about a sibling field (Noether). State the contract.

**Struck:** dt-1796271837 · families seated: Maxwell + Noether, Carnot, Tesla (Wu disabled). Per-family strikes follow the synthesis, in arrival order (Noether, Carnot, Tesla; Maxwell composed in-process).

Citations check: 0 cited paths beside the bundle, 0 not sent.

## Per-family verdicts

| Family | Verdict | One line |
|---|---|---|
| Maxwell (Claude) | RECAST | The options all keep a name travelling with every read; a value reader (task 25's `JsonValue`) removes it for dictionaries. B's "thousands" counted: 1,027 literal-key reads vs 32 non-literal. |
| Noether (DeepSeek) | RECAST | A lint and a deprecation leave all three doors compiling; state the invariant over the whole refusal object, not just `toString`. |
| Carnot (GPT) | RECAST | No API that takes a provenance-free `String` can guarantee anything; make default refusals name-free, with names as an explicit disclosure mode. `wanted` is a channel too. |
| Tesla (Grok) | RECAST | The string must be gone before the exception exists; map doors and dictionary reads store indexes; remove the `String` constructor on a version. Grouping, labels and traces read `.field`. |

## Fatal flaws (deduped, most severe first)

1. **The bet (A + deprecation) closes no door.** A lint on non-literal reader keys holds only where it's enabled and can be laundered through one wrapper. A deprecated `String` constructor stays callable for years. `FieldPath.named(senderString)` is the same producer one call inward. Raised by all four. DISPOSITION: drop the bet; the recast below closes doors by removal, and says plainly which door stays open and why.
2. **The note never picks its trust surface: `toString` alone, or the whole refusal object.** C protects only the printer, but `.field` feeds grouping, labels, traces and tests. Raised by Noether, Carnot, Tesla. DISPOSITION: the invariant covers the whole refusal object (`field`, `wanted`, message). C and D are rejected as stated.
3. **Door 2 (`of` / `withFields` / `MutableJsonObject`) stays open, and "positions below the top level" fails on the note's own example,** `JsonObject.of(jsonDecode(body))`. Provenance is gone at the `Map` boundary, so depth is the wrong frame. Raised by Noether, Tesla, Maxwell. DISPOSITION: these doors store positions only, at every depth. Their `toJson` diagnostic (`createdAt is not a JSON value`) moves to a door that takes names from the call site (see the recast).
4. **The dictionary case needs a read with no key slot, not a better-behaved key.** Raised by all four (Maxwell: a value reader; the rest: a dictionary door storing indexes). DISPOSITION: a dictionary read whose refusals hold an index and never the key. The 32 non-literal reads in the workspace migrate to it.
5. **Door 3: the public `JsonFieldException(String field, String wanted)`.** It accepts sender text in both `field` and `wanted` (Carnot). Raised by Noether, Carnot, Tesla. DISPOSITION: replace it with `JsonFieldException.at(FieldPath, wanted)`, and remove the `String` constructor in a named breaking version, not an open-ended deprecation. `wanted` keeps its "a phrase the code wrote" contract, documented; checked_json can't verify where a caller's phrase came from.
6. **No Dart type marks a compile-time literal.** So a public name constructor called with a runtime string is the one residual that can't be closed by types (Tesla). DISPOSITION: a named, accepted residual. One lint on `FieldPath.named` in checked_json's recommended options, documented as a residual and not as the closure.
7. **The cost was priced on an invented number, and the harm wasn't sized.** Maxwell: B's "thousands of call sites" is really 1,027 literal-key reads against 32 non-literal ones, and the note never says who is harmed by an ordinary sender key in a log once 0.5.1 quotes it. DISPOSITION: the recast carries the counts. Harm is sized as secret-bearing keys (credential files, pasted personal data) and identities in observability.

## The recast, folded from all four

- **Code-named reads keep their names:** `json.string('text')` refusing with `` `text` `` stays. Its name is the 97% case and the diagnostic everyone needs. The doc must say plainly that `reader(String)` can still carry a datum if a caller passes one. So "cannot" holds for every door below *except* a caller who calls a code-name reader with a sender's string, and the dictionary read exists so that nobody needs to.
- **Dictionary reads:** a read with no key slot: `JsonValue` from task 25 (`entries` yield `(key, JsonValue)`; `value.asNumber()` refuses with a position), or a `dictionary(...)` door. Choosing between them is task 25's design.
- **Map doors:** `of`, `withFields` and `MutableJsonObject` name positions at every depth.
- **Exceptions:** `JsonFieldException.at(FieldPath, wanted)` is the public constructor, and the `String` one goes in the next breaking version. Its one residual (`FieldPath.named` with a runtime string) gets a lint, labelled a residual.

## Open decisions for Nick

1. **Do map doors lose key names in `toJson` refusals?** `createdAt is not a JSON value` becomes `{4} is not a JSON value`, unless a name-taking writer is added. That's a real diagnostic cost on our own code's most common failure.
2. **Is a breaking version (0.6.0) acceptable to remove the `String` constructor?** It's called in at least five packages, and the 0.5 wave is still in progress.
3. **Fold task 25 (`JsonValue`) into this design?** Every family that looked at the dictionary case wanted a read with no key slot, and that is `JsonValue`.

## Disposition

RECAST. Fold the above into `refusal-field-names.md` and re-strike (at most three rounds). PR 14 (0.5.1) stays held per Nick's decision. None of these changes is a fix to PR 14's own leaks; all are the next layer.


---

## NoetherNullPointer's Design Strike

**Verdict:** RECAST

**Summary:** The invariant at stake is provenance conservation: a sender-chosen string must not become a field name in any refusal, but the proposed A+piece B leaves `String`-typed doors open and replaces a structural guarantee with a lint/deprecation.

**Producer first:** The bad outcome is that a refusal/log for untrusted input contains a sender-chosen key, enabling log spoofing or leaking sender-controlled text. The trigger is external: a sender writes an unexpected key. The producer is ours: checked_json’s refusal construction takes a field name as a raw `String` and writes it into `JsonFieldException.field`/`toString`; the same type carries code literals and decoded data, erasing provenance. It reaches refusals through (1) reader key from `JsonObject.keys`, (2) `of`/`withFields`/`MutableJsonObject` given a decoded map, and (3) public `JsonFieldException(String, String)`. This producer can be made unable to produce the harm: represent every refusal path as a `FieldPath` whose named segments are code-literal-only and whose data-derived segments are positions; make readers and map constructors take that path type, or provide a separate data door that emits only positions; remove the public raw-`String` exception constructor. Then a sender string cannot enter `field` or the message except by an explicit caller-side `FieldPath.named(senderString)`, which is a new producer and can be linted/forbidden. The design’s preferred A+piece B does not do this: it leaves readers taking `String`, leaves `of` naming keys, and deprecates rather than removes the public `String` constructor. So the producer is not removed; it is documented and linted.

**Fatal flaws:**
- **Door 1 survives Candidate A.** The reader still accepts `String k`; `for (final key in object.keys) object.number(key)` compiles and produces a refusal naming the sender’s key. The proposed lint is a guard, not a type; the doc itself admits “a lint, not the type, holds the line.” Flaw class: unremoved producer / guard-instead-of-structure. Make it impossible: readers take `FieldPath`/`FieldName`, or `keys` cannot be fed to a naming reader; then the lint is unnecessary.
- **Door 2 survives Candidate A.** `of`/`withFields`/`MutableJsonObject` still accept `Map<String, dynamic>` and name keys. `JsonObject.of(jsonDecode(body))` compiles and silently breaks the documented assumption. The design only asks whether this is common enough to justify positions; it does not close the producer. Flaw class: unremoved producer / documenting a trust boundary instead of enforcing it. Make it impossible: type the map key as `FieldPath`, or make `of` emit positions for all keys and add a separate trusted constructor.
- **Door 3 is not closed by deprecation.** Adding `JsonFieldException.at(path, wanted)` and deprecating `JsonFieldException(String, String)` leaves old code producing the exact bad outcome, and `FieldPath.named(senderString)` remains a one-call bypass. If the invariant is “cannot,” a deprecated constructor is not a conserved quantity. Flaw class: broken invariant / under-counted migration. Remove or make the raw constructor private/internal; if backward compatibility is required, narrow the claim to “new code cannot” and track old code as debt.
- **The threat model is split between `field` and `toString`.** Candidate C is described as removing the log leak “for every door at once” while leaving `field` intact, but the opening bad outcome includes `field`. If structured loggers record `e.field`, C does not remove the leak; if only `toString` is the log surface, C may be simpler than A+piece B. The design never decides which surface is the trust boundary. Flaw class: wrong option-frame / under-specified threat model.
- **A lint is not an invariant.** A lint rule can be disabled, not run, or missed in generated code; it cannot make a sender string unable to become a field name. The doc’s confidence thins exactly here. Flaw class: check-instead-of-structure.

**What holds:**
- The diagnosis is correct: the producer is checked_json’s refusal construction accepting an untyped `String` field name and writing it into `field`/`toString`.
- The three doors are correctly identified.
- The `FieldPath` shape (`named`, `element`, `position`) is the right structural primitive.
- The dictionary door with positions for data-derived keys is a sound API for the common data-keyed case.
- Candidate B is the strongest structural direction; Candidate C/D are honest tradeoffs if the threat model is narrowed to default `toString` logs.
- 0.5.1’s removal of control characters and other sender text is necessary but not sufficient.
- The out-of-scope items (`toString` of objects, values in refusals) are reasonable.

**If RECAST, what to fold back:**
- State the invariant precisely: “No refusal object—not just its `toString`—contains a string that originated in decoded data. Named segments are only for field names that appear as literals/consts in code; any data-derived segment is a position/element index.”
- Choose B fully or narrow to C/D. If B: make all reader field arguments take `FieldPath`/`FieldName` with separate `FieldPath.named` and `FieldPath.position`; change `of`/`withFields`/`MutableJsonObject` to take a map keyed by `FieldPath`, or provide `ofData` that uses positions and deprecate `of` for wire data; remove the public `JsonFieldException(String, String)` or make it private/internal; add `JsonFieldException.at(FieldPath, wanted)` as the only public constructor. Do not rely on lint for the invariant; keep lint as a migration aid.
- If C/D: state that the threat model is only default `toString` logs; make `toString` use positions for any data-derived segment, keep structured `field` for tests; document that logging `field` is out of scope. Then A’s lint is unnecessary for log leak, but still needed if `field` is logged.
- Add a test that `JsonObject.of(jsonDecode('{"sender":"x"}'))` cannot produce a refusal containing `"sender"`; if it can, document it as accepted debt rather than a closed door.
- Add a test that `JsonFieldException('sender', 'x')` is impossible or deprecated and not used; if deprecation remains, do not claim closure.
- Count call sites for readers vs the public exception constructor and decide whether B’s breakage is justified; the design currently prices B as “thousands” but does not price the ongoing risk of A’s lint-held door.

---

## CarnotCodeCarver's Design Strike

**Verdict:** RECAST

**Summary:** A plus a deprecated constructor reduces accidents but cannot establish the stated guarantee. Fold back to name-free refusal data and rendering, with named diagnostics as an explicit disclosure mode. No real engine matches the Carnot cycle; a reviewer's job is to say how far short we are. Here, the lint adds machinery without removing the source of diagnostic entropy.

**Producer first:** The harm is sender-controlled text entering logs through checked_json refusals. The trigger is untrusted input reaching a failing read or conversion. Our producer is the exception construction and rendering path that copies arbitrary String arguments into field and message. That producer can be removed: make the default refusal representation contain only structural positions and library-controlled reason codes. Exact field names cannot simultaneously remain in that representation under an API that accepts arbitrary strings without provenance.

**Fatal flaws:**
- make sender-text disclosure through default refusals impossible: remove arbitrary strings from their stored diagnostic payload and render positions plus library-controlled reasons; then literal-key lints and provenance guards become unnecessary for this guarantee.
- The proposed fold-back leaves all three doors usable. Dynamic reader keys remain accepted; of still names top-level keys from arbitrary maps; deprecated String constructors still produce the same disclosures. This is migration guidance, not closure of the producer.
- FieldPath.named(String) relocates the trust decision without establishing it. A caller can pass the same sender key to the new constructor. Neither a wrapper type nor an explicit fromData alternative proves that callers chose the correct constructor.
- The threat model omits wanted. The public constructor accepts arbitrary text there too. If the guarantee covers caller-built checked_json exceptions, sanitizing field names alone leaves another direct sender-text channel.
- C does not satisfy the bundle's own bad-outcome definition: sender text remains in field and can reach structured exception logging. Its safety depends on downstream logging behavior that this API cannot enforce.
- The design undercounts compatibility cost. Removing names changes exception fields, messages, tests, and any consumers interpreting paths. Deprecation can stage that change, but cannot provide the final guarantee while the old producing paths remain active.

**What holds:**
- The distinction between external trigger and internal producer is correct.
- A dictionary reader is useful: entry positions express dictionary failures without echoing keys. It improves the API even though it cannot secure the existing String readers.
- D directly addresses the field-name channel. Its diagnostic loss is a real tradeoff, not something a lint eliminates.
- Dijkstra: "Simplicity is prerequisite for reliability." One safe refusal representation is easier to reason about than several constructors with informal provenance rules.

**If RECAST, what to fold back:**
- Choose the contract explicitly: default checked_json-generated refusals retain no sender text. Use structural paths and closed reason codes; keep custom explanatory strings outside that guarantee.
- Retain String reader arguments for lookup, but never copy them into default refusals. Provide named diagnostics only through an explicit disclosure mode whose weaker contract is documented.
- Apply the safe representation consistently to readers, map constructors, nested conversion failures, and public exception construction. Treat any compatibility period as an acknowledged period without the guarantee.
- Keep the dictionary door for usability. Verify the disclosure contract across field, message, toString, and structured exception serialization, including adversarial wanted arguments.


---

## Tesla, the Arc-Prophet's Design Strike

Tesla: "If you want the secrets of the universe, think in energy, frequency and vibration."

**Verdict:** RECAST

**Summary:** The bet keeps the sender's string alive inside the refusal and posts a lint, a deprecation, and a top-versus-nested heuristic where the string could have been dropped, so the known leaks still compile and the night path still names wire keys.

**Producer first:** The harm is an on-call record whose field identity a sender chose: the log line, the error group, the metric label, the trace attribute. The trigger is an unexpected key in untrusted JSON, and it stays outside us. The producer is ours, and it is the copy of a `String` into `JsonFieldException.field` and the message `toString` prints, after `string(String)`, `JsonObject.of(Map<String, dynamic>)`, and `JsonFieldException(String, String)` have already erased literal-versus-datum. Door 2 can be made unable to produce it: a `Map` that has crossed `of` / `withFields` / `MutableJsonObject` has no provenance at any depth, so those refusals must store an index and discard the key, or the map's key type must be one `jsonDecode` cannot inhabit. Door 1's in-use loop (`for (key in object.keys) object.object(key)`, the airlock shape in the doc) can be made unable the same way: a dictionary read whose failure path has no key slot. Door 3 can be made unable by removing the `String` constructor, so a caller cannot hand `inputs.$key` to the type. Those three deletions retire the non-literal lint, the deprecation, and "positions only below the top" for those doors. What cannot be removed is a public name constructor called with a runtime string: Dart has no type for a compile-time literal, and a `const` constructor may still be invoked without `const`. That residual is why one lint on the name constructor remains; the reason is the language, and it covers only that constructor.

**Fatal flaws:**
- Make a sender's words impossible inside a refusal built from a map or a dictionary read: discard the key at those doors and store an index, and key `of` / `withFields` / `MutableJsonObject` by a name type that `jsonDecode` does not return, so `JsonObject.of(jsonDecode(body))` cannot compile into a named refusal. Then the lint, the deprecation, and positions-only-below-the-top become unnecessary on those doors. The design's bet in "What I'd bet on" adds those checks and leaves the copy in place.
- "No caller breaks" is the resonant crack in candidate A. The success line in "The question for the strike" is that a sender string cannot become a field name. The two producers the doc names still compile: airlock's `object.object(key)` loop, and annotation_shapes' `JsonFieldException('inputs.$key', 'a string')`. A rule in `is_lint_rules` holds only in packages that turn it on. One wrapper, `read(JsonObject o, String key) => o.object(key)`, plus one ignore, launders every key through a blessed suppression. At 3am the package that never adopted the lint still logs the sender's key, and CI never hummed.
- The top-versus-nested rule fails on the document's own example. "Candidate shapes" A names top-level keys of `of` and switches to positions only below that. `JsonObject.of(jsonDecode(body))` is wire data at the top, and that refusal still speaks the sender's key. Daytime `toJson` is the common vibration; the rare wire call is the one that arcs. Provenance was already gone at the `Map` boundary, so depth is the wrong frame.
- Deprecation and `FieldPath.named` move the same producer one keystroke inward. Door 3 is outside the library, and the doc says so: the public constructor leaks a sender key through the type whatever checked_json does internally. A deprecated `String` constructor remains callable for years, and `FieldPath.named('inputs.$key')` is that constructor in a new robe. `named` is the inviting name; `fromData` is the one that tells the truth and will go unused, because it destroys the diagnostic the caller wanted. If a data segment retains the string and merely declines to print it, the next `toString`, Sentry fingerprint, or `attributes['json.field'] = e.field` prints it anyway. The string has to be gone before the object exists.
- Candidate C welds three consumers into one string and then tries to make only the printer safe. `field` is specified as the channel for programs and tests, so programs will group, label, and route on it. Escaping the waveform leaves the identifier. The inverse pressure is just as loud: a log that says `field 3` of a document the README forbids logging pushes the on-call to log the object once, under the incident. Object key order is also a poor crystal — insertion order is a decoder accident — so `{3}` often cannot be walked back to a key even when the payload is in hand. Code names (`createdAt`) are the diagnostic that keeps that shadow channel from opening. Tests can assert the structured path; the log form can stay names-from-code plus indexes.

**What holds:**
- Trigger and producer are already split cleanly, and quoting or escaping is correctly rejected. A sanitized sender key is still a sender-chosen identity.
- `parse` already names positions, values are already absent from refusals, and the 0.5.1 work on [checked_json#14](https://github.com/enspyrco/checked_json/pull/14) has cleared the refusals the library itself was fabricating from raw text.
- A dictionary entry has no name that came from code. An index is the honest identity there, and the developer's loop variable still holds the key in a debugger.
- The third door is real: the exception type is a conduit for every downstream package, so an internal rendering change cannot close it.

**If RECAST, what to fold back:**
- Replace "What I'd bet on" with a split bar. Impossible: map doors and dictionary reads do not retain sender strings; the public refusal has no `String` field-name constructor after a named removal version. Residual, with the Dart reason written next to it: one literal-only lint on `FieldName.named` / `FieldPath.named`, living in checked_json's recommended analysis options. State that this lint is not the closure of doors 1–3.
- Delete the top-versus-nested sentence. `of`, `withFields`, and `MutableJsonObject` either take a name-typed key, or store indexes only. The migration that keeps `toJson` diagnostics is a call-site name (`FieldName` as the map key, or the writer/reader methods that already take the literal at the call), so encode errors keep `createdAt` without trusting a `Map<String, dynamic>`.
- Specify the dictionary reader as a path with no key parameter on failure (`{3}`, string dropped before `JsonFieldException` is constructed). The airlock loop migrates onto it. `reader(String)` may remain for this generation, and the doc should say plainly that it can still copy a datum until a later break, so "cannot" is false for that signature.
- Specify `JsonFieldException.at(FieldPath, wanted)` as the constructor, with removal of the `String` constructor on a version, not an open-ended deprecation. Data segments store an index only. `toString` renders code names and indexes. Tests assert the path structure. Add one paragraph on the observability blast — grouping, labels, traces — so a later change does not "restore" the key by printing `.field`.


---

## MaxwellMergeSlam's Design Strike

**Verdict:** RECAST

**Summary:** All four options keep a field name travelling with every read, but a dictionary value doesn't need a name at the moment it's read, and a reader over a single value (the sealed `JsonValue` that task 25 is already designing) dissolves doors 1 and 3 rather than guarding them.

**Producer first:** The harm is a sender's string inside a refusal that gets logged. The producer is the API shape `reader(String name)`: to read a value at all, the caller must hand over its key, so the key travels into the refusal. Every option in the note guards that shape. A names positions, B types the name, C drops names from the message, D drops them everywhere. None removes it. It can be removed: let a value be read without a name. `for (final (key, value) in table.entries) value.asNumber()` refuses with "not a number". The caller, who alone knows the key's provenance, decides whether to add the key. Door 3's leak (`JsonFieldException('inputs.$key', …)` in annotation_shapes) only exists because a value can't be read without a name and a path, so it goes with door 1. Door 2 (`of` given a wire map) is a separate producer: `of` taking a `Map` at all, when wire data should arrive as a JsonObject. The planned `use_json_object` lint and the AGENTS.md rule "nothing reads a map by key" already point there.

**Fatal flaws:**
- WRONG OPTION-FRAME (Design note, "Candidate shapes"). A through D are all variations on "what to do with the name the reader was given". The frame assumes a read needs a name. A value-level reader (`JsonValue` with `asString()`, `asNumber()`, … refusing without a name) removes the name from the read, so nothing has to be done with it. The note even lists "the private path type" under B without asking why a path exists for a dictionary value at all. The dissolving alternative is already half-designed in another task (25, the sealed JsonValue that TEL asked for), and the note doesn't mention it. John McClane: "Come out to the coast, we'll get together, have a few laughs."
- CHECK WHOSE PRODUCER COULD BE REMOVED (A, and "What I'd bet on"). The bet leans on a lint ("reader whose key argument is not a literal or const") to hold the line. That's a check guarding the producer `reader(String)`, and the note admits its confidence thins exactly there. Under the value-reader shape, the lint becomes unnecessary for dictionaries: `table.entries` plus a value reader can't name a key unless the caller writes it in.
- UNSTATED ASSUMPTION / UNMEASURED BLAST RADIUS (B). "Thousands of call sites" was never counted. I counted during this strike (grep across ~/git/orgs/intersyntactic): about **1,027** typed-reader calls with a literal key, and **32** with a non-literal key. So B breaks around a thousand sites to protect 32. And the dictionary case the whole note is about is 3% of reads, all of which can be found by a grep for a non-literal argument. The note should carry those numbers, and they favour E (below), which touches only the 32.
- UNSTATED ASSUMPTION (The producer). The note assumes the harm is "a sender's string in a log" without saying who is harmed and how. A dictionary key the sender chose is the sender's own data, and logging it reveals nothing the sender doesn't know. The real cases are narrower: a key that is a secret (chat_gpt_driver's credential files; a person's pasted data used as keys), and log injection. 0.5.1 already closes log injection by quoting. If the note can't name who is harmed by an ordinary dictionary key in a log, the cost it's willing to pay for B or C is mispriced.
- MISSING FAILURE MODE (door 2). Positions below the top level of `of` don't help `JsonObject.of(jsonDecode(body))`, whose top-level keys are the sender's. The note half-says this, then still lists it as mitigation. Either `of` stops being a wire door (a lint, or `parse` as the only `Map` door for decoded data), or door 2 stays open. Positions on nested levels are cost without closure.

**What holds:**
- The producer section is honest. It names the three doors with real call sites (airlock's routing table, annotation_shapes' `inputs.$key`), not hypotheticals.
- Scoping out values and `toString` is right: 0.5.1 already pins values out of refusals.
- Deprecating the `String` constructor in favour of a path type (the half of B in the bet) keeps old callers working and gives new ones a better tool. It holds whichever frame wins.

**If RECAST, what to fold back:**
- Add option E, the value reader. A sealed `JsonValue` (string / number / boolean / null / list / object, from task 25), with `asString()` and friends that refuse without a name; `JsonObject.entries`/`values` yielding `JsonValue`s; `table.number(k)` stays for code-named fields. Document dictionaries as `entries` plus value readers. Compare E against A to D on the same three doors.
- Merge this design with task 25 (the sealed JsonValue for TEL), or explicitly decide not to. They're one type.
- Count the reader call sites before citing a number for B's cost.
- Say who is harmed by an ordinary sender key in a log, given 0.5.1's quoting, and price the options against that, not against "any sender string".
- For door 2, choose between "`of` is not a wire door, enforced by the planned lint" and "leave it documented". Drop "positions below the top level" as a half-measure.



---
---

# Round 2 (dt-1796272926): RECAST, 4 of 4

Folded into the note as round 3. Main convergence (Maxwell, Carnot, Tesla): a path is a property of the walk, not of a value; `JsonObject` is shared data reached by several paths. Also: the `of` tradeoff contradicts the invariant as stated (narrow it honestly); `wanted` is a residual beside `named`; `asParsed` needs the `parsed` exception contract; the lint is mis-targeted (about 3 dictionary reads vs about 14 literal-passing helpers); the decoder return change has 18 callers. Rejected: the JsonNull vs parse(null) collision (a null input is JSON null, so `parse` returns `JsonNull`; Dart null means a non-JSON input such as a DateTime).


---

## MaxwellMergeSlam's Design Strike

**Verdict:** RECAST

**Summary:** The design closes the doors round 1 named, but its dictionary story loses its path the moment a value is itself an object, and its residual lint is aimed at the wrong population: most variable-key reads are literal-passing helpers, not dictionaries.

**Producer first:** The harm is a sender's key in a refusal. The producer, `reader(String)` copying its argument, is now bypassed rather than guarded for dictionaries: `fields` hands back the key, and `JsonValue` reads the value without it. That's a real removal. Two producers remain. (1) A path is lost through `asObject()`, a new outcome this design creates: `JsonObject` is shared, path-less data, so it can't carry the `{3}` it was reached by. Its readers then refuse with a name and no position, and the caller compensates by naming the key, which is the leak again. That can be made impossible: `JsonValue.decodedAs(fromJson)` prefixes the value's path, exactly as `decoded` prefixes a name. Then no caller needs to name a key to get context. (2) The residual lint guards `reader(String)` against non-literals. That lint is not removable (Dart has no literal type), but it is mis-targeted (below).

**Fatal flaws:**
- MISSING FAILURE MODE ("The dictionary read"; "JsonValue carries the path"). `for (final (key, v) in table.fields) v.asObject().string('name')` refuses as `` `name` is not a string ``, with no `{3}`: `asObject()` returns the shared `JsonObject`, which has no path, so the position is dropped. That's precisely the case where a developer reaches for `'$key.name'` and leaks the key. The note's "a JsonValue carries the path it was reached by" holds for scalars and silently fails for objects and lists. Fold: path-prefixing decode on `JsonValue` (`v.decodedAs(Thing.fromJson)` → `{3}.name`), and say explicitly that `asObject()` drops context.
- UNSTATED ASSUMPTION / MISCOUNT ("Counts"). I supplied the "1,027 vs 32" in round 1, and it conflates two populations. Reading the non-test hits: only three are dictionary reads over data keys (docking_station's `byAddress.object(key)`, airlock's routing table, teams_module's `{for (k in e.keys) k: e.string(k)}`). The other ~14 are helpers that receive a literal from their caller (`jid(String field)`, `_parse(json, 'from', …)`, call_settings' `json.string(key)` helpers). "The leak lives in the 32" is false: it lives in about 3.
- WRONG TARGET (Residual lint). A lint on "reader argument not a literal or const" fires on every one of those ~14 helpers, all false positives, and the cheapest suppression is an ignore on exactly the line where a real dictionary read would sit. A lint whose common case is a false positive teaches people to suppress it. Either target the lint at the actual shape of the leak (a reader whose argument is the loop variable of iterating that same object's `keys`/`entries`/`fields`), or drop it and rely on `fields` plus `JsonValue` being easier. Thomas Crown: "Do you want to dance, or do you want to win?"
- UNDER-COUNTED BLAST RADIUS ("doors in"). `decodeJsonRefusingDuplicateKeysAndUnsafeIntegers` returning `JsonValue` breaks 18 files in the workspace that call it, mostly as `JsonObject.parse(decode…(t))`. That's a second migration on top of the five packages losing the `String` constructor. Either keep the function returning `Object?`, add `JsonValue.decode` beside it, and deprecate later, or count this cost in the 0.6.0 wave explicitly.

**What holds:**
- `JsonObject implements JsonValue` inside one library: sealed, map-compatible, and no storage change. It's the right shape for TEL and the least disruptive one.
- Removing the `String` constructor in 0.6.0, and moving the three named producers to a `FieldPath`, closes door 3 by removal, as round 1 asked.
- Door 2 is written down as a named tradeoff with an owner, a cost and a mitigation, not papered over.
- The invariant now covers `field`, `wanted` and the message, and names its residual honestly.

**If RECAST, what to fold back:**
- Add `JsonValue.decodedAs<T>(T Function(JsonObject))` (and a list form), which prefix the value's path. State that `asObject()` drops path context, and that `decodedAs` is the way to keep it.
- Replace "the leak lives in the 32" with the measured split (about 3 dictionary reads, about 14 literal-passing helpers), naming the three dictionary sites as the migration list.
- Retarget or drop the residual lint: flag a reader called with the loop variable of iterating the same object's keys or entries, not every non-literal.
- Keep `decodeJsonRefusingDuplicateKeysAndUnsafeIntegers` returning `Object?` in 0.6.0 and add `JsonValue.decode`; or list its 18 callers in the wave.


---

## NoetherNullPointer's Design Strike

**Verdict:** RECAST

**Summary:** The conserved quantity is provenance: a sender-chosen string must not survive into a refusal’s identity, but the design still lets decoded data become a named field through `of`/`withFields`/`MutableJsonObject` and through `wanted`, so the invariant is documented rather than conserved.

**Producer first:** The bad outcome is a sender-chosen key or phrase becoming the `field`, `wanted`, or message of a refusal, then flowing into logs, error grouping, metric labels, traces, or tests. The trigger is external: untrusted JSON contains an unexpected key. The producer is ours: checked_json’s refusal-construction API accepts untyped `String` names and copies them into `JsonFieldException`, chiefly through `reader(String)`, `JsonObject.of(Map<String, dynamic>)` / `withFields` / `MutableJsonObject`, and public exception construction. It can be removed for the library-owned doors: dictionary reads can take no key slot (`JsonValue.asNumber()` refusing with `{3}`), and map doors can either store positions only or require a key type that `jsonDecode` cannot inhabit. The irreducible residual is a caller explicitly passing a sender string to `FieldPath.named` or a named reader, because Dart has no compile-time-literal type. The design correctly names that residual, but it does not remove the other producers; it leaves `of` naming wire keys and keeps `wanted` as an arbitrary `String`.

**Fatal flaws:**
- **`of` / `withFields` / `MutableJsonObject` remain wire-to-name producers.** Section 3 says these keep naming keys, and `JsonObject.of(jsonDecode(body))` still compiles and can produce a refusal containing the sender’s key. That directly contradicts “The invariant” section’s claim that refusals contain no string from decoded data. The docs and planned `use_json_object` lint are checks guarding the producer, not a structural removal of it. Flaw class: unremoved producer / accepted tradeoff that breaks the stated invariant.
- **`reader(String)` still accepts a variable key.** The new `JsonValue` dictionary read removes the *need* for the 32 variable-key reads, but it does not make `object.number(k)` unable to produce a sender-named refusal. The residual lint on non-literal reader arguments can be disabled, missed in generated code, or laundered through one wrapper. Flaw class: check-instead-of-structure.
- **`wanted` is an open sender-text channel.** Section 2 keeps `JsonFieldException.at(FieldPath where, String wanted)`, and the invariant explicitly covers `wanted`. A caller can pass sender text there; documenting it as “a phrase the code wrote” is a contract, not a conserved invariant. Flaw class: under-specified trust surface / unremoved producer.
- **The residual is under-counted.** The design names `FieldPath.named(senderString)` as the one residual, but while `of` and named readers still name wire keys, the same producer exists one call inward. Flaw class: broken invariant / residual under-count.
- **The version plan prices a break without delivering the guarantee.** Removing the `String` constructor in 0.6.0 is the right direction, but the 0.6.0 design still leaves `of` as a wire door, so packages migrate into a system whose headline invariant still fails on its own example. Flaw class: under-counted migration / wrong option-frame.

**What holds:**
- The diagnosis is correct: the producer is checked_json’s refusal construction accepting untyped `String` field names and copying them into `field`, `wanted`, or the message.
- The three doors are correctly identified.
- `FieldPath` (`named`, `element`, `position`) is the right structural primitive.
- The `JsonValue` dictionary read is a sound API for data-keyed reads: it gives the caller the key while refusing with a position.
- Removing `JsonFieldException(String, String)` in a named breaking version is the right direction.
- 0.5.1’s quoting and control-character work is necessary, though not sufficient.
- The Dart residual — no compile-time-literal type — is real and honestly named.

**If RECAST, what to fold back:**
- State the invariant exactly: “No refusal object built by checked_json from decoded data contains any sender-chosen string in `field`, `wanted`, or message. Named segments are only for names that appear as literals/consts in code; every data-derived segment is a position or element index.”
- Close door 2 structurally: make `of`, `withFields`, and `MutableJsonObject` either store positions for all keys, or take a key type that `jsonDecode` cannot inhabit. Move the `toJson` diagnostic (`createdAt is not a JSON value`) to a call-site name-taking writer/reader, not to a constructor fed a wire `Map`.
- For named readers, either remove `reader(String)` in the breaking version or explicitly narrow the guarantee: data-derived keys must go through the no-key `JsonValue` read; `reader(String)` is only for code-literal names and remains a documented residual.
- Make `wanted` a closed reason type or explicitly exclude caller-supplied `wanted` from the guarantee. Provide safe constants for every refusal checked_json itself generates.
- Add a compile-time or test-level witness: `JsonObject.of(jsonDecode('{"sender":"x"}'))` must either not compile or must not produce a refusal containing `"sender"`. If it can, record it as accepted debt, not as a closed door.
- Keep the lint only for the irreducible `FieldPath.named(senderString)` residual; do not use a lint as the mitigation for library-owned map doors.

---

## CarnotCodeCarver's Design Strike

**Verdict:** RECAST

**Summary:** The dictionary reader removes wasted work: callers no longer supply a key merely to inspect its value. But the safety claim exceeds the accepted contract, and path ownership remains undefined. no real engine matches the Carnot cycle; a reviewer's job is to say how far short we are. Here, diagnostic entropy survives at the map boundary.

**Producer first:** The harm is secret-bearing keys or sender-chosen identities entering logs, grouping, metrics and traces. The trigger is untrusted data reaching a failing conversion. Our producers are named readers, map validation and public exception construction copying arbitrary strings into diagnostics. Dictionary value readers remove one producer. Map constructors retain another by explicit decision; named paths and wanted retain caller-controlled channels. These producers can be structurally removed from default diagnostics through positional paths and closed reasons. Keeping named diagnostics is an accepted usability tradeoff, so the contract must identify those exceptions instead of claiming universal exclusion.

**Fatal flaws:**
- Make sender-key disclosure through map validation impossible: use positions for ordinary map ingestion and reserve named diagnostics for an explicit trusted construction path; then documentation and a future lint are unnecessary for that guarantee. Nick has accepted retaining the existing producer, which is a valid product decision, but requires narrowing the invariant. The current invariant names only the reader residual while map constructors also violate it.
- The decoder mitigation is false for object roots. JsonObject remains a Map, so returning JsonValue does not mean nobody receives a Map to pass to of. Runtime dispatch, pattern matching or narrowing can recover JsonObject and feed it to map APIs. This coupling survives the return-type change; do not count that change as closing the map door.
- A path belongs to an occurrence in a document, but JsonValue makes it a property of the value. The design does not explain how a JsonObject can remain unchanged while also carrying different paths when reached beneath two parents, through a dictionary position, or after insertion into another object. Mutating shared path state causes incorrect attribution; retaining its previous path can carry names across a positional boundary. Specify contextual views or separate value storage from read location before committing to this representation.
- The refusal guarantee lacks a parser-adapter contract. asParsed(X.parse, wanted) introduces both caller text and parser failures, but the design does not say whether parser exceptions are propagated, wrapped, or incorporated into diagnostics. A parser can include its input in an error. Define which exceptions checked_json builds and how those exceptions acquire only the current structural path and the supplied code-authored reason.
- The rollout separates API removal from the migration that establishes the claimed benefit. Replacing a String exception constructor with FieldPath.named can mechanically preserve the same disclosure. The 32 variable-key reads and custom refusal producers need identified migrations to value readers; constructor removal alone is not evidence that these producers disappeared.

**What holds:**
- Dictionary iteration yielding a key separately from a positional value reader removes unnecessary name plumbing.
- Covering field, wanted and message correctly includes structured observability consumers.
- Removing the String constructor establishes a clear migration boundary, while acknowledging that FieldPath.named still accepts arbitrary strings.
- Keeping literal-key readers avoids disrupting the 1,027 ordinary reads for the 32 dictionary cases.
- Dijkstra: "Simplicity is prerequisite for reliability." Separate stored JSON values from contextual diagnostic locations to avoid making every value carry traversal history.

**If RECAST, what to fold back:**
- State a conditional contract: safe decoding and positional reads do not introduce decoded strings into library-built refusals; named readers, named paths, caller-supplied wanted and map construction have explicit caller obligations or accepted exceptions.
- Honor the accepted map decision, but remove the claim that a JsonValue return type eliminates Map access. Record map-constructor disclosure as an ongoing exception.
- Specify path composition, rebasing and alias behavior. Prefer a lightweight read cursor containing storage plus FieldPath, with JsonObject retaining its existing map behavior.
- Define parser failure handling without copying parser messages, input values or foreign paths into newly built refusals.
- Make the release gate concrete: migrate identified dictionary reads and custom refusal producers, and verify nested dictionary paths, shared objects reached through different parents, and parser errors containing secret text.


---

Tesla: "If you want the secrets of the universe, think in energy, frequency and vibration."

## Tesla, the Arc-Prophet's Design Strike

**Verdict:** RECAST

**Summary:** `of` still sings sender keys under an invariant that claims silence, `parse`'s Dart null beats against `JsonNull` on the same `Object?` storage, and one path glued to the stored `JsonObject` makes `author` and `{2}` the same mass ringing two names until someone solders the key back on.

**Producer first:** The harm is a refusal whose `field`, `wanted`, or message is a string the sender chose, so a log, an error group, a metric label, or a trace attribute carries their identity, or a key that is itself a secret. The trigger stays outside: an unexpected key, a credential file read as a dictionary, pasted data used as keys. The producer is ours: we copy a `String` into `JsonFieldException` after the type has already forgotten whether it was a literal.

The residual lint in §2 guards `FieldPath.named` and non-literal reader arguments. That producer cannot be removed. Dart has no type for a compile-time literal, a `const` constructor can still be called without `const`, and the same `String` slot is what puts `` `text` `` into the 1,027 code-named diagnostics. The lint stays for that reason, and only for that reason.

The §3 mitigations (docs, the deferred `use_json_object` lint, "a decoder that returns `JsonValue` gives nobody a `Map`") guard a second producer: `of` / `withFields` / `MutableJsonObject` copy map keys into refusals. That producer can be removed while `createdAt is not a JSON value` stays. Names enter through call-site writers; wire bytes enter through `decode`, whose failures are positions or root. Those mitigations then become unnecessary. The sentence that nobody has a `Map` is already false: `dart:convert`'s `jsonDecode` still returns `Map<String, dynamic>`, and `JsonObject` itself remains a `Map`.

`JsonValue.parse` returning Dart null is a fallback welded to the refusal path. On `Object?` storage, Dart null is already JSON null, and §1 also has `JsonNull`. One sentinel cannot be both "not JSON" and "JSON null". That fallback can be removed.

**Fatal flaws:**
- Make a sender key inside an `of` / `withFields` / `MutableJsonObject` refusal impossible, and keep `` `createdAt` ``: those doors take names only from call-site writers (`set('createdAt', value)`, a name type `jsonDecode` does not return). Wire input enters only through `JsonValue.decode` / `JsonObject.decode`, which refuse with a position or root. Then §3's docs, the "nobody has a `Map`" sentence, and the deferred use_json_object lint are unnecessary for this invariant. Nick's diagnostic stands. The open `Map<String, dynamic>` door is a price that buys nothing the writers do not already pay, and it falsifies "## The invariant" on the document's own example, `JsonObject.of(jsonDecode(body))`. A test written against the invariant's first sentence will pass by never calling `of`.
- Make the null collision impossible: §1 stores fields as `Object?`, represents JSON null as `JsonNull`, and has `JsonValue.parse(Object?)` return Dart null for "anything not a JSON value". Those three cannot be implemented together. `parse(null)` is either JSON null or a miss. The first nullable field either vanishes or refuses as not-JSON, and a quiet miss is a worse leak than a loud refusal, because the payload continues without the cell. This one arcs in the first migration, before any on-call page.
- §1 puts the access path on the `JsonValue`, and `JsonObject` is the stored map, not a wrapper minted per read. The same instance is reached by `object('author')` and by `fields` as `{2}`. One path field cannot be both coordinates. Bake positions in at decode and the 1,027 code-named diagnostics become `{n}`. Write the path onto the instance at first access and a later named refusal speaks whatever walk touched it last. The "least sure" notes (list wrappers, path cost on a known field) are this coupling humming. `json.string('text')` never needed a path-bearing value. Leaves stay pure data. The coordinate lives on the walk that is about to refuse.
- §1's dictionary refusal `{3} is not a finite number` is not a location once a proxy, a database document type, or a re-encode permutes keys. The key is still in the caller's hands, on purpose, so the 32 sites will write `'$key: $e'` or log the object to make `{3}` mean something. That log is outside 0.5.1's quoting, and if the object is a credential file the page contains the whole secret, which is the harm this design priced. The pressure lands back on the type: the first "debugging" patch adds `JsonValue.key`, and the string exists again before the exception is built. `wanted` is the same open wire tonight. The invariant covers it, and the §2 lint does not. `asParsed(X.parse, wanted)` and `JsonFieldException.at(path, wanted)` take a sender string with no residual named beside them.

**What holds:**
- Trigger and producer are split cleanly, and the harm is sized: secret-bearing keys, and sender-chosen identity in grouping, labels, and traces. Quoting from 0.5.1 is the right closure for injection and is correctly left there. [checked_json#14](https://github.com/enspyrco/checked_json/pull/14) stays the held predecessor.
- A sealed `JsonValue` makes "pass the decoded value" a type: handing `decode`'s result as text is a compile error. That is the right closure for TEL's ask, and `JsonObject` remaining one case of the seal, still a read-only `Map`, keeps `jsonEncode` and map patterns alive.
- `fields` yielding a value whose refusal is built with no key slot is the door the 32 actually need. The counts (1,027 literals, 32 variables) price the break honestly.
- Removing `JsonFieldException(String, String)` on 0.6.0, with `at(FieldPath, wanted)` as the constructor, is the right break. `field` rendered from a path, plus a structured `path` for tests and groups, matches how those consumers already read.
- Code-named reads keeping `` `text` `` is the diagnostic that stops the on-call from logging the object. The Dart residual on `named` and on reader arguments is real, and labelling the lint as a residual is the right amplitude for it.

**If RECAST, what to fold back:**
- In "## The invariant", name the residuals in the same breath as the claim: a code-name reader and `FieldPath.named` can still carry a datum; `wanted` is a phrase the caller wrote; checked_json's own phrases stay constants. Delete any sentence that says a 0.6.0 decoder leaves nobody a `Map`.
- In §3, keep `` `createdAt` `` by splitting the door. Writers take call-site names. `of(Map<String, dynamic>)` stops being the wire entrance. `JsonValue.parse` must not wrap a raw map by calling that namer. State one test: a wire map cannot reach a naming refusal through any public constructor.
- In §1, specify `parse(null)` as `JsonNull`. A non-JSON `Object` throws, or returns a miss type that is not Dart null and not `JsonNull`. Drop "returns null" as the negative result.
- In §1, take the path off the stored object. `fields` yields a located view whose coordinate is an index only; `asString` / `asNumber` / `asParsed` refuse from that view. Stored `JsonObject` and `JsonList` stay `Object?` until asked, with no path field to overwrite. Decide the list there: data stored as `List<Object?>`, `JsonValue` minted on access, same as the object. That answers both "least sure" notes.
- Next to the `{3}` example, write that object order is not identity across a re-encode, and that `JsonValue` has no key field. One quoting disclosure, called by the caller who already holds the key, so the 32 do not invent a second channel. Add `wanted` and the `asParsed` wanted argument to the same residual lint as `named`, or take caller `wanted` out of the invariant.
- In "Version and rollout", price callers of `decodeJsonRefusingDuplicateKeysAndUnsafeIntegers` who branch on `Map` / `List` / `String` / `num`. That break is wider than the five packages that build their own refusals.



---
---

# Round 3 (dt-1796273147): Maxwell SOUND; Noether, Carnot, Tesla RECAST


---

## MaxwellMergeSlam's Design Strike

**Verdict:** SOUND

**Summary:** With the path moved onto the walk, the dictionary read refuses as `{3}.name` without ever holding the key. The two exceptions are stated with owners and reasons, and what's left are small specification gaps, not flaws in the shape.

**Producer first:** The producer, a read that needs the key and copies it, is removed for the dictionary case. `decodedFields` hands the key to the caller for building the result, and the walk, not the key, locates any refusal. A bad key can be refused without naming it, too: `read` throws `.at(FieldPath.root, 'a sign-in name')` and the walk turns that into `` `{3}` is not a sign-in name ``. So airlock's case doesn't need the key in the refusal even to reject the key. The remaining producers are named exceptions with reasons: `of`, by Nick's decision with an owner and mitigation, and caller-passed names and `wanted`, because Dart has no literal type. The lint was rightly dropped rather than kept as a check that mostly fires on helpers that pass literals.

**Fatal flaws:**
- none

**What holds:**
- Values as pure data, paths on walks: this removes round 2's coupling (one `JsonObject`, many paths) rather than managing it, and it reuses the `decoded`/`decodedList` prefixing that 0.5.1 already ships and tests.
- The measured site list (3 dictionary reads, ~14 literal-passing helpers, 1,027 literal reads) makes the migration finite and checkable.
- Keeping `decodeJsonRefusingDuplicateKeysAndUnsafeIntegers` returning `Object?` removes the 18-caller migration round 2 priced, at no cost to the invariant.
- `JsonValue.parse` distinguishes `JsonNull` (JSON null) from Dart null (not JSON). Tesla's round-2 collision doesn't arise.
- The invariant now says plainly what it doesn't cover. Rocky: "It ain't about how hard you hit." A guarantee that names its holes is one people can rely on.

**If RECAST, what to fold back:** (nothing blocking; specification gaps to close while building)
- `JsonList` needs the list form of the walk (`list.decodedEach(read)`, prefixing `[i]`), or `asList()` loses element positions the way `asObject()` would have lost field positions.
- State `==`/`hashCode` for the scalar cases (by value, `1 == 1.0` as `JsonObject` already does), so `JsonValue`s can be compared and put in sets.
- `decodedFields` returns `Map<String, T>`. Say that a caller wanting a different key type maps the result. The bad-key refusal above is the pattern to document.


---

## NoetherNullPointer's Design Strike

**Verdict:** RECAST

**Summary:** The conserved quantity is provenance — a sender-chosen string must not become a field name in a refusal — but the design still lets `of`/`withFields`/`MutableJsonObject` copy wire keys into refusals and leaves `wanted` and named readers as unguarded channels, so the invariant is documented rather than conserved.

**Producer first:** The harm is a sender-chosen key or phrase becoming the `field`, `wanted`, or message of a refusal, then flowing into logs, error grouping, metric labels, or traces, or a key that is itself a secret. The trigger is external: untrusted JSON contains an unexpected key. The producer is ours: checked_json's refusal-construction API copies an untyped `String` into `JsonFieldException`, through three doors — (1) a named reader `reader(String)` fed a key from `object.keys`/`entries`, (2) `of`/`withFields`/`MutableJsonObject` naming the keys of a wire `Map`, (3) public `JsonFieldException(String, String)` and its `wanted` argument. Door 1 is removed for the dictionary case by `decodedFields` + `JsonValue` value readers that take no key slot; door 3 is removed by replacing the `String` constructor with `at(FieldPath, wanted)` in 0.6.0. Door 2 is removable — type the map key as a name type `jsonDecode` cannot inhabit, or make those doors store positions and move the `createdAt` diagnostic to a call-site writer — but the design chooses to keep the producer and guard it with docs and a deferred lint. `wanted` is a fourth channel, removable by a closed reason type or an explicit disclosure mode, left as a documented contract. The irreducible Dart residual (`FieldPath.named(runtimeString)`, a named reader with a runtime string) cannot be removed by types; the design names it honestly, but then drops the lint that round 2 had aimed at it, leaving the residual unguarded as well as irreducible.

**Fatal flaws:**
- **Door 2 (`of`/`withFields`/`MutableJsonObject`) is a removable producer kept alive for a diagnostic.** §"The invariant" exception 1 and §3 admit `JsonObject.of(jsonDecode(body))` names wire keys; the design's own example falsifies the invariant's first sentence. The mitigations are docs and a deferred `use_json_object` lint — a check guarding the producer, not a structural removal. Class: unremoved producer / check-instead-of-structure. Make it impossible: key those constructors by a `FieldName`/`FieldPath` type `jsonDecode` cannot return, or store positions for all keys and move `createdAt is not a JSON value` to a call-site writer/reader that already holds the literal. Then the docs and the lint become unnecessary for this door.
- **`wanted` is an open sender-text channel with no closed type and no lint.** §1 `asParsed(X.parse, wanted)` and §3 `JsonFieldException.at(FieldPath where, String wanted)` copy a caller `String` into the refusal. Exception 2 states it, but the design then says it "lints none of it," and the residual lint round 2 proposed for `FieldPath.named` is dropped in round 3. Class: under-specified trust surface / unremoved producer. Either make `wanted` a closed reason type (library constants plus an explicit `Disclosure` wrapper for caller text), or state that the invariant excludes caller `wanted` and the named reader outright, with the residual named next to the claim.
- **`{3}` is a transient coordinate, not an identity, and §2 overclaims it as "the honest identity".** §2 says "the caller has the key and the decoded text in hand if it needs to map it back." That is true only at the moment of refusal; once the refusal is logged, `{3}` is ambiguous across re-encodes, proxies, and database round-trips, because object order is a decoder accident. Class: unstated assumption / under-priced diagnostic cost. State the non-stability next to the example and price the observability cost: a log line saying `{3}` cannot be mapped back to a key without the exact decoded payload.
- **`decodedFields` returning `Map<String, T>` does not fit one of its three target sites.** §2's "least sure" admits the airlock case builds a map keyed by a parsed key type, not `String`. The central API for the dictionary case is misshapen for the case that motivated it. Class: wrong option-frame / unfinished API. Generalize the key (`decodedFields<K, V>`) or provide a `decodedEach` yielding `(key, value)` pairs so airlock can build its own keyed collection without a refusal ever holding the key.
- **The named reader `reader(String)` still accepts a datum and is not linted; the residual lint is gone entirely.** §2 exception 2 says "The design removes every reason to pass a datum ... and lints none of it." But `json.string(k)` with a sender key still compiles and still copies the key into the refusal. "Removes every reason" is an ergonomic claim, not a structural one. Class: check-instead-of-structure / under-mitigated residual. Either remove `reader(String)` in the breaking version, or state plainly that the invariant holds only for walks (`decoded`, `decodedList`, `decodedFields`) and that named readers are an accepted residual with no lint — and say which.
- **`JsonValue.parse(Object?)` uses Dart null as a "not JSON" sentinel beside `JsonNull`.** §1 returns `JsonNull` for null input and Dart null for a `DateTime`. A caller must distinguish "JSON null" from "not JSON" on the same `Object?` storage; a quiet miss can continue as if the cell were null. Class: sentinel. Prefer a miss type that is neither Dart null nor `JsonNull`, or throw for non-JSON, so the two cases cannot be confused.
- **`decodedFields` prefixes every `JsonFieldException` thrown by `read` unconditionally.** §2 assumes `read` only throws about the field it was given or its descendants. A `read` that validates a cross-field invariant and throws `JsonFieldException.at(FieldPath.named('other'), …)` gets misattributed as `{3}.other`. Class: unstated assumption. State the contract (`read` must not throw a refusal about a sibling field), or only prefix when the exception's path is empty or rooted at the given position.

**What holds:**
- The diagnosis is correct: the producer is checked_json's refusal construction accepting an untyped `String` field name and copying it into `field`, `wanted`, or the message.
- The three doors are correctly identified, and the counts are now measured (1,027 literal-key reads, ~14 literal-passing helpers, ~3 dictionary reads).
- `FieldPath` (`named`, `element`, `position`) is the right structural primitive.
- The `JsonValue` + `decodedFields` dictionary read is a sound API for data-keyed reads: it hands the caller the key and refuses with a position, removing the key slot from the value read.
- Removing `JsonFieldException(String, String)` in a named breaking version is the right direction, and `decodeJsonRefusingDuplicateKeysAndUnsafeIntegers` keeping `Object?` avoids the 18-caller migration.
- `asParsed` following the `parsed` contract (never passing on the parser's exception) is correct.
- The Dart residual — no compile-time-literal type — is real and honestly named.
- 0.5.1's quoting and control-character work is necessary, though not sufficient.

**If RECAST, what to fold back:**
- Close door 2 structurally: make `of`/`withFields`/`MutableJsonObject` take a key type `jsonDecode` cannot inhabit, or store positions for all keys. Move the `createdAt` diagnostic to a call-site writer (`set('createdAt', value)`) that already holds the literal. The `use_json_object` lint becomes a migration aid, not a closure.
- Make `wanted` a closed reason type or an explicit disclosure mode; if caller text must pass through, name it in the invariant as an exclusion, and add it to the same residual as `FieldPath.named`.
- State that `{3}` is a position within one decode, not stable across re-encodes, and that mapping it back requires the decoded payload in hand. Price the observability cost next to the example.
- Resolve the `decodedFields` shape: generalize the key type or provide `decodedEach` yielding `(key, value)` so the airlock case can build a map keyed by its parsed type without a refusal naming the key.
- Decide `reader(String)`: remove it in 0.6.0, or state explicitly that the invariant holds only for walks and that named readers are an accepted residual with no lint.
- Replace the Dart-null sentinel in `JsonValue.parse` with a miss type or an exception; do not use the same `Object?` storage for "not JSON" and "JSON null".
- State the `decodedFields` contract on `read`: it may only refuse about the field it was given or its descendants, or the prefixing is unsound.
- Add a test that `JsonObject.of(jsonDecode('{"sender":"x"}'))` cannot produce a refusal containing `"sender"`; if it can, record it as accepted debt in the invariant, not as a closed door.

---

## CarnotCodeCarver's Design Strike

**Verdict:** RECAST

**Summary:** The previous provenance and path-ownership defects are folded back convincingly. One release-blocking API mismatch remains: the dictionary operation cannot directly produce the result required by a named migration. no real engine matches the Carnot cycle; a reviewer's job is to say how far short we are.

**Producer first:** The harm is secret-bearing keys or sender-chosen identities entering logs, grouping and traces. The external trigger is a failing read of untrusted data. Our producer is copying key strings into refusals. Positional dictionary traversal removes that copy; pathless values remove shared traversal state. Map constructors retain naming by an explicitly accepted decision, while named readers, named paths and wanted retain explicit caller obligations. Structurally removing those remaining channels would require changing the accepted diagnostic contract; they are exceptions, not newly closed doors.

**Fatal flaws:**
- Make a discarded intermediate dictionary unnecessary: define the positional walk independently of its result collection; then airlock can build its typed-key map directly. decodedFields returns Map<String, T>, but airlock needs a map keyed by parsed sign-in names. The advertised migration therefore requires a second traversal, an ignored result map, or side effects hidden inside a value-producing callback. This is a known requirement from one of only three target consumers, not an optional future generalization. Settle that operation before committing the public API.

**What holds:**
- Values carry no paths. The enclosing walk prefixes failures, preserving nested names without mutating shared objects or manufacturing contextual wrappers.
- The invariant now states its exceptions, including map construction and caller-supplied wanted. Repeating those accepted tradeoffs as undisclosed defects would waste another review cycle.
- asParsed suppresses parser FormatException details, closing the previously unspecified input-text channel for that adapter.
- Removing the String exception constructor creates a concrete migration boundary; retaining the decoder's Object? result avoids an unrelated 18-caller migration.
- Dropping the noisy non-literal lint is justified by the measured population: three dictionary reads versus roughly fourteen literal-passing helpers.
- Dijkstra: "Simplicity is prerequisite for reliability." Separating traversal from stored data reduces diagnostic entropy.

**If RECAST, what to fold back:**
- Use a positional visitor as the primitive, such as void visitFields(void Function(String key, JsonValue value) read). Callers build their required collection directly; retain decodedFields only if its String-keyed convenience earns its place.
- Show the complete airlock migration, including parsing a key and refusing an invalid key without copying it into wanted or a named path. This establishes that the new operation removes the original producer for the actual consumer.
- Resolve JsonList toward the stated storage model: retain raw JSON storage and expose JsonValue views on demand. Specify asList's return type and demonstrate nested list traversal retaining the enclosing dictionary position.
- Gate release on the three dictionary migrations and four exception-building packages, with behavioral witnesses for nested positional paths, shared objects reached through different walks, and parser errors containing secret text.


---

Tesla: "If you want the secrets of the universe, think in energy, frequency and vibration."

## Tesla, the Arc-Prophet's Design Strike

**Verdict:** RECAST

**Summary:** The pathless value is true, and the only prefix that can still hear a nested failure is a `catch` around a fluent call that has already returned, so `inputs{3}` and `{3}.name` are two hums of a coordinate nobody is holding when the leaf refuses.

**Producer first:** The harm is a refusal whose `field`, `wanted`, or message is a string the sender chose, so a log line, an error group, a metric label, or a trace attribute carries their identity, or a key that is itself a secret. The trigger stays outside: an unexpected key, a credential file read as a dictionary, pasted data used as keys. The producer is ours: we copy a `String` into `JsonFieldException` after the type has forgotten whether it was a literal.

The docs on `of` and the planned `use_json_object` lint (exception 1) guard one producer: `of` / `withFields` / `MutableJsonObject` copy the keys of whatever `Map` they were given. That producer can be removed while `` `createdAt` is not a JSON value `` stays. Encode failures take their names from the call site that already wrote the literal. Wire bytes enter through `decode`, whose failures are a position or the root. The decision quoted in the note is the phrase. Naming every key of every map is a wider blast than that phrase, and it is the credential-file case the opening harm prices. Those two mitigations then become unnecessary.

`decodedFields`'s `(String key, JsonValue value)` closure is a second producer of the same copy. The key is in the only closure that throws the refusal, beside `string`, `FieldPath.named`, and `asParsed(..., wanted)`. That coupling can be removed: the value-read closure takes `JsonValue` alone, and the key is paired by position after the read returns. Exception 2 stays for a caller who already holds a `String` and passes it on purpose. It stops being the shape of the migration itself.

`JsonValue.parse`'s Dart-null return is a sentinel. The bad outcome is a non-JSON cell (the `DateTime` inside a broken `toJson`) vanishing, so the payload continues and fails later as an empty-path "the value is not…", far from `createdAt`. The producer is `parse` mapping "not JSON" to `null`. It can be removed: a non-JSON `Object` refuses with the same loud conversion failure `of` exists to report. `parse(null)` is already `JsonNull`. One miss type that is neither Dart null nor `JsonNull` is the other lawful shape. The fallback can go.

`asParsed` replacing a parser failure with `wanted` guards a producer that cannot be removed: the parser is caller code, and its exception can carry the raw value. The catch is the right structure. It is specified only for `null` and `FormatException`. Any other throw still crosses the boundary with the value inside.

The residual that cannot be removed is a public name slot called with a runtime string: `FieldPath.named`, a code-name reader, and `wanted`. Dart has no type for a compile-time literal, and a `const` constructor can still be invoked without `const`. The note lints none of it. That is the right amplitude for the language limit. It is not a closure of the two producers above.

**Fatal flaws:**
- Make a wire key inside an `of` / `withFields` / `MutableJsonObject` refusal impossible, and keep `` `createdAt` ``: those doors take names only from call-site writers, and wire input enters only through `JsonValue.decode` / `JsonObject.decode`. Then exception 1's docs and the `use_json_object` lint are unnecessary. The note's own first harm is a credential file read as a dictionary. That file is a `Map` with no `toJson` author, and exception 1 sings every secret key in its refusal. The lint lives in another repo's future issue, off in whatever package performs the read, which is the 3am path. A test written against the invariant's first sentence passes by never calling `of`. Owner and acceptance are recorded. The blast they accepted is the harm the document opened with, purchased by a mechanism the `createdAt` phrase does not require.
- Make a nested name survive a pathless value: the coordinate has to be a cursor minted per walk, holding storage plus `FieldPath`, returned by `object` / `asObject` / `decodedFields`. Stored `JsonObject` and `JsonList` stay shared data with no path field. Section 1 says a value carries no path, and that the same `JsonObject` is `author` from one parent and `{2}` from another. Section 2 then says the walk prefixes, "as `decoded` and `decodedList` already do," and the migration example claims `json.object('inputs').decodedFields(...)` refuses as `inputs{3}`. Those two sentences cannot be implemented together. `object('inputs')` returns the stored map and pops. The leaf `string('name')` throws afterwards. A `catch` inside `decodedFields` can prepend `{3}` to whatever the leaf threw. It cannot prepend `meta`, because `object('meta')` returned successfully and took its frame with it. The worked example `v.asObject().string('name')` → `` `{3}.name` `` is the one depth where the leaf itself adds the only name. The document underneath, `v.asObject().object('meta').string('name')`, arrives as `` `{3}.name` `` with `meta` gone. At implementation, someone restores `inputs{3}` by writing the path onto the shared `JsonObject` "just for the prefix." The next walk finds `author` and `{2}` as one mass, and the last touch wins. The render already disagrees with itself: `` `{3}.name` `` has a dot, `inputs{3}` has none. `field` is still what grouping, labels, and traces read. Two grammars means two fingerprints for one failure, locked in by the four packages that move onto `.at` in 0.6.0. Close the least-sure note in the same move: a list stores `List<Object?>` and mints on access, the same as the map. A `JsonList` that eagerly holds `JsonValue`s is a second lattice of aliases waiting for that path field.
- Make the dictionary callback unable to name the key it was handed: `decodedFields` reads with `T Function(JsonValue value)`, and the key meets the value only in the result, paired by position. The signature in section 2 puts `String key` in the closure that throws, "for building the result," and names airlock as the reason. Airlock's failure is a sign-in string that will not parse. That string is an identity, which is the harm. The convenient refusal is `FieldPath.named(key)` or `asParsed(SignIn.parse, key)`, and the outer prefix then seals it as `` `{3}.<the sign-in>` ``. The position at the head makes the path look structural while the tail is still the sender's. teams_module's present shape is `e.string(k)`. The migration that preserves today's diagnostic is the leak, written inside the new door. The return type `Map<String, T>` misses the same site from the other side. Airlock's result is keyed by a parsed sign-in, and two raw keys that parse to one sign-in collapse in a `Map` with no refusal at all. The position never rings, because the value read succeeded. The least-sure note hears a type mismatch. The night path is a silent drop, or the site staying on `object(key)` because the new door does not fit. The key also outlives the callback only as `{3}`. Object order is the decoder's insertion order. Once the exception reaches a reporter that no longer has the callback's stack, `{3}` cannot be walked back, and the incident log is the whole object, outside 0.5.1's quoting. If that object is the credential file, the page contains the secret this design priced. `JsonValue` growing a `key` field will be the first debugging patch, and the string will exist again before the exception is built.
- Make `parse`'s quiet miss impossible, and keep duplicate-key and unsafe-integer refusals on every door the mitigations recommend. Exception 1 sends outside data to `JsonObject.decode`, `JsonValue.decode`, or `parse`. `decode` refuses what today's decoder refuses. `parse(Object?)` is specified only as `JsonNull` for a null input and Dart null for a `DateTime`. A broken `toJson` that today throws `` `createdAt` is not a JSON value `` becomes, after the recommended migration, a null the caller can miss. The first nullable field vanishes, and the payload continues. That is a worse leak than a loud refusal, and it arcs in the first migration, before any on-call page. `parse(jsonDecode(body))` is the other recommended door, and it is already decoded: duplicate keys have collapsed and unsafe integers have been coerced, which is the pair of holes `decodeJsonRefusingDuplicateKeysAndUnsafeIntegers` exists to close. The 18 callers who stay on the strict function are the old wave. The new wave is taught onto the loose one by the mitigation sentence.

**What holds:**
- Trigger and producer are split cleanly, and the harm is sized: secret-bearing keys, and sender-chosen identity in grouping, labels, and traces. Quoting stays in 0.5.1, on [checked_json#14](https://github.com/enspyrco/checked_json/pull/14), which stays the held predecessor.
- A sealed `JsonValue` makes "an already-decoded value" a type, so passing text where a value is required fails to compile. `JsonObject` remains one case of the seal and a read-only `Map`, so `jsonEncode` and map patterns live. Storage stays put.
- A value that carries no path is the right mass. Shared data reached by two walks was the round-2 crack, and section 1 states it. The cursor belongs on the walk. The value stays pure.
- Removing `JsonFieldException(String, String)` in 0.6.0, with `.at(FieldPath, wanted)` as the constructor, closes the public string door by deletion. `path` beside a rendered `field` is the right split for tests and groups. The four packages and the three dictionary sites are a real migration list.
- `asParsed` refusing on null or `FormatException` with `wanted`, and refusing to forward the parser exception, is the right contract for the throw it names. Code-named reads keeping `` `text` `` is the diagnostic that keeps the on-call from dumping the object. The counts (three dictionary sites, about fourteen literal-passing helpers, 1,027 literals) price the break honestly. Dropping the non-literal lint is right: its common fire was those helpers, and a suppression there is a suppression on the line that matters. Keeping `decodeJsonRefusingDuplicateKeysAndUnsafeIntegers` on `Object?` keeps the 18. Saying a `JsonValue` return is not a mitigation, because a `JsonObject` is a `Map`, is the sentence round 2 needed.

**If RECAST, what to fold back:**
- In the invariant, keep exception 2 (code-name readers, `FieldPath.named`, caller `wanted`) as the residual Dart cannot close. Rewrite exception 1 so the conserved phrase is `` `createdAt` is not a JSON value `` from a call-site writer, and a wire `Map` has no public constructor that copies its keys into a refusal. Delete the docs-and-lint mitigation as the closure of that door. State one witness: a credential-shaped `jsonDecode` result cannot reach a refusal that contains those keys through `of`, `withFields`, `MutableJsonObject`, or `parse`.
- In section 1, specify the cursor. `object`, `asObject`, and the dictionary walk return a located view (storage plus `FieldPath`), never the stored map. Stored objects and lists stay `Object?` until asked, with no path field. Value readers refuse from the cursor they were called on, so `object('inputs').decodedFields(...)` yields `inputs{3}` and `object('meta').string('name')` yields `meta.name` after the intermediate call has returned. Pick one render grammar and use it in both examples. Say that `{n}` is the decoded order, that order dies at a re-encode, and that a cursor has no key field.
- In section 2, change the closure to `T Function(JsonValue value)`. Pair the raw key into the result by position after a successful read. Give airlock a result that can be keyed by the parsed type without building `Map<String, T>` first, and say a parsed-key collision refuses with the two positions and neither string. State that a `JsonFieldException` thrown from the closure is prefixed only when its path is relative to that value, so an absolute path built with `named(key)` is not laundered under `{3}`.
- In the doors-in paragraph, make `JsonValue.parse` refuse a non-JSON `Object` the way `of` refuses it today, with `parse(null)` still `JsonNull`. Send wire text to `JsonValue.decode` / `JsonObject.decode` only. Say in one line that `parse` of an already-`jsonDecode`d `Object` cannot see duplicate keys or the original integer text, so it is not a strict door.

