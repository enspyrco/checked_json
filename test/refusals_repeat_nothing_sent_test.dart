import 'dart:convert';

import 'package:checked_json/checked_json.dart';
import 'package:test/test.dart';

/// Planted in every key and value a refusal could repeat.
const secret = 'PLANTED-sk-9f2c';

/// A backslash, spliced in so an expected escape is built at run time
/// rather than written out in this file.
const bs = r'\';

/// Every way checked_json refuses input, each fed the [secret] wherever the
/// sender chooses what is written.
final refusals = <String, void Function()>{
  // Wire text that isn't JSON, as jsonDecode refuses it.
  'an unterminated string': () => JsonObject.decode('{"a": "$secret'),
  'a stray word': () => JsonObject.decode('{"a": "$secret", $secret}'),
  'a bad escape': () => JsonObject.decode('{"a": "$secret\\q"}'),
  'a bad number': () => JsonObject.decode('{"$secret": 1.2.3}'),
  'trailing text': () => JsonObject.decode('{"a": 1} "$secret"'),
  'an unclosed object': () => JsonObject.decode('{"$secret": [1, 2'),
  // A browser's JSON.parse message quotes text like these, so the message
  // must be checked_json's own; this VM run guards that it is.
  'a bare word': () => JsonObject.decode(secret),
  'a bare word in an object': () => JsonObject.decode('{"a": $secret}'),
  'a stray letter first': () => JsonObject.decode('u{"a": "$secret"}'),
  // What checked_json refuses on top of jsonDecode.
  'a number too large for a double': () =>
      JsonObject.decode('{"$secret": 1e400, "b": "$secret"}'),
  'a duplicate key': () => JsonObject.decode('{"$secret": 1, "$secret": 2}'),
  'an unsafe integer': () =>
      JsonObject.decode('{"$secret": 99999999999999999999, "b": "$secret"}'),
  'nesting too deep': () => JsonObject.decode(
      '{"$secret": "$secret", "a": ${'[' * 600}${']' * 600}}'),
  'not an object': () => JsonObject.decode('["$secret"]'),
  'replacing, two keys the same once replaced': () =>
      JsonObject.decodeReplacingNonInterchangeCharacters(
          '{"$secret$bs' 'ufdd0": 1, "$secret$bs' 'ufdef": "$secret"}'),
  'replacing, a real duplicate key': () =>
      JsonObject.decodeReplacingNonInterchangeCharacters(
          '{"$secret": 1, "$secret": "$secret$bs' 'ufdd0"}'),
  'the raw decoder, a duplicate key': () =>
      decodeJsonRefusingDuplicateKeysAndUnsafeIntegers(
          '[{"$secret": 1, "$secret": 2}]'),
  'the raw decoder, bad text': () =>
      decodeJsonRefusingDuplicateKeysAndUnsafeIntegers('["$secret"'),
  // A value already decoded, through parse.
  'parse, nesting too deep under a key': () => JsonObject.parse(
      jsonDecode('{"$secret": {"$secret": ${'[' * 600}${']' * 600}}}')),
  'parse, a value that is not JSON under a key': () => JsonObject.parse({
        secret: {secret: DateTime(2026)},
      }),
  'parse, a key that is not a string': () => JsonObject.parse({
        secret: <Object?, Object?>{1: secret},
      }),
  // of, withFields and MutableJsonObject are for objects our own code
  // builds, so their refusals name its keys; immutable_test holds that.
  // strictly, a key the decoder never reads, at each depth.
  'strictly, an unread key': () =>
      JsonObject.decode('{"$secret": "$secret"}').strictly((r) => r.has('a')),
  'strictly, an unread key in a decoded object': () =>
      JsonObject.decode('{"q": {"$secret": 1}}').strictly(
          (r) => r.decoded('q', (o) => o.strictly((r) => r.has('a')))),
  'strictly, an unread key in a decoded list': () =>
      JsonObject.decode('{"qs": [{"$secret": 1}]}').strictly(
          (r) => r.decodedList('qs', (o) => o.strictly((r) => r.has('a')))),
  // A reader on a field the code names, holding the sender's value.
  'string': () => JsonObject.decode('{"a": ["$secret"]}').string('a'),
  'integer': () => JsonObject.decode('{"a": "$secret"}').integer('a'),
  'number': () => JsonObject.decode('{"a": "$secret"}').number('a'),
  'boolean': () => JsonObject.decode('{"a": "$secret"}').boolean('a'),
  'object': () => JsonObject.decode('{"a": "$secret"}').object('a'),
  'list': () => JsonObject.decode('{"a": "$secret"}').list('a'),
  'strings': () => JsonObject.decode('{"a": [1, "$secret"]}').strings('a'),
  'objects': () => JsonObject.decode('{"a": ["$secret"]}').objects('a'),
  'parsed': () => JsonObject.decode('{"a": "$secret"}')
      .parsed<String>('a', (s) => null, WantedPhrase('an id')),
  'parsed, a parse that throws with the text as source': () =>
      JsonObject.decode('{"a": "$secret"}')
          .parsed('a', int.parse, WantedPhrase('a count')),
  'parsed, a parse that throws with the text in its message': () =>
      JsonObject.decode('{"a": "$secret"}').parsed<int>(
          'a', (s) => throw FormatException('bad $s'), WantedPhrase('a count')),
  // A parse can carry the text in an Error as easily as in an Exception.
  'parsed, a parse that throws an ArgumentError holding the text': () =>
      JsonObject.decode('{"a": "$secret"}').parsed<int>(
          'a', (s) => throw ArgumentError.value(s), WantedPhrase('a count')),
  'parsed, a parse that throws a StateError holding the text': () =>
      JsonObject.decode('{"a": "$secret"}').parsed<int>(
          'a', (s) => throw StateError(s), WantedPhrase('a count')),
  // Code outside our own lints can throw any object.
  'parsed, a parse that throws a string': () =>
      JsonObject.decode('{"a": "$secret"}')
          // ignore: only_throw_errors
          .parsed<int>('a', (s) => throw s, WantedPhrase('a count')),
  'parsed, a parse that throws with a stack trace it wrote': () =>
      JsonObject.decode('{"a": "$secret"}').parsed<int>(
          'a',
          (s) => Error.throwWithStackTrace(
              StateError('bad'), StackTrace.fromString(s)),
          WantedPhrase('a count')),
  'oneOf': () => JsonObject.decode('{"a": "$secret"}')
      .oneOf<String>('a', const ['x', 'y'], (s) => s),
  'decoded': () => JsonObject.decode('{"a": {"b": "$secret"}}')
      .decoded('a', (o) => o.integer('b')),
  // A dictionary, keyed by the sender, read by position.
  'decodedFields': () =>
      JsonObject.decode('{"t": {"ok": {"n": 1}, "$secret": {"n": "$secret"}}}')
          .object('t')
          .decodedFields((v) => v.asObject().integer('n')),
  'decodedFields, the caller refusing a key by where': () {
    for (final (:where, :key, value: _)
        in JsonObject.decode('{"t": {"$secret": 1}}')
            .object('t')
            .decodedFields((v) => v.asInteger())) {
      if (key.isNotEmpty) {
        throw JsonFieldException.at(where, WantedPhrase('a sign-in'));
      }
    }
  },
  'decodedFields inside strictly': () =>
      JsonObject.decode('{"$secret": "$secret"}')
          .strictly((r) => r.decodedFields((v) => v.asInteger())),
  // Any JSON value, through its own doors and readers.
  'JsonValue.decode, a duplicate key': () =>
      JsonValue.decode('[{"$secret": 1, "$secret": 2}]'),
  'JsonValue.decode, bad text': () => JsonValue.decode('"$secret'),
  'JsonValue.decode, a number too large': () =>
      JsonValue.decode('[1e400, "$secret"]'),
  'JsonValue.parse, a value that is not JSON under a key': () =>
      JsonValue.parse([
        {secret: DateTime(2026)},
      ]),
  'JsonValue.parse, not JSON at all': () => JsonValue.parse(DateTime(2026)),
  'value, absent': () => JsonObject.decode('{"$secret": 1}').value('a'),
  'asString': () => JsonValue.decode('{"$secret": 1}').asString(),
  'asInteger': () => JsonValue.decode('"$secret"').asInteger(),
  'asNumber': () => JsonValue.decode('"$secret"').asNumber(),
  'asBoolean': () => JsonValue.decode('"$secret"').asBoolean(),
  'asObject': () => JsonValue.decode('["$secret"]').asObject(),
  'asList': () => JsonValue.decode('{"$secret": "$secret"}').asList(),
  'asParsed, a parse that throws with the text as source': () =>
      JsonValue.decode('"$secret"')
          .asParsed(int.parse, WantedPhrase('a count')),
  'asDecodedJson, a duplicate key': () =>
      JsonValue.parse('{"$secret": 1, "$secret": 2}').asDecodedJson(),
  'asDecodedJson, bad text': () =>
      JsonValue.parse('{"$secret": $secret}').asDecodedJson(),
  'asDecodedJson, not a string': () =>
      JsonValue.decode('{"$secret": "$secret"}').asDecodedJson(),
  'asDecodedJson, a read inside it': () =>
      JsonValue.decode('{"a": "{\\"$secret\\": \\"$secret\\"}"}')
          .asObject()
          .value('a')
          .asDecodedJson()
          .asObject()
          .integer('b'),
  'valueAtKeyFromData, a value of the wrong kind': () =>
      JsonObject.decode('{"$secret": "$secret", "a": 1}')
          .valueAtKeyFromData(secret)!
          .asInteger(),
  'valueAtKeyFromData, a field inside it': () =>
      JsonObject.decode('{"$secret": {"n": "$secret"}}')
          .valueAtKeyFromData(secret)!
          .asObject()
          .integer('n'),
  'a list element read by position': () =>
      JsonValue.decode('[1, "$secret"]').asList().last.asInteger(),
};

void main() {
  for (final MapEntry(key: name, value: refuse) in refusals.entries) {
    test('$name: refused without repeating anything sent', () {
      try {
        refuse();
      } on FormatException catch (e, trace) {
        expect(e.source, isNull, reason: 'source carries the text');
        expect(e.toString(), isNot(contains(secret)));
        expect('$trace', isNot(contains(secret)),
            reason: 'a trace the caller wrote is passed on');
        if (e is JsonFieldException) {
          expect('${e.path}', isNot(contains(secret)));
          expect(e.wanted, isNot(contains(secret)));
        }
        return;
      }
      fail('not refused');
    });
  }

  // The VM's own message never holds the text, so the loop above passes on
  // the VM even if the platform's message were passed on. A browser's does
  // hold it; pinning the message holds the VM run to checked_json's words.
  test('text that is not JSON is refused in checked_json words', () {
    for (final text in [secret, '{"a": $secret}', '{"a": 1} x', '[1,']) {
      expect(
        () => JsonObject.decode(text),
        throwsA(isA<FormatException>()
            .having((e) => e.message, 'message', 'not JSON text')),
        reason: text,
      );
    }
  });

  test('a name that is not a plain token is quoted and escaped', () {
    for (final (name, written) in [
      ('a\rb', r'"a\u000db"'),
      ('a\nb', r'"a\u000ab"'),
      ('a${String.fromCharCode(0x2028)}b', '"a${bs}u2028b"'),
      ('a${String.fromCharCode(0x202E)}b', '"a${bs}u202eb"'),
      ('a"b', r'"a\"b"'),
      (r'a\b', r'"a\\b"'),
      ('a b', '"a b"'),
      ('plain_Name-1\$', 'plain_Name-1\$'),
    ]) {
      expect(
        () => JsonObject.of({name: DateTime(2026)}),
        throwsA(isA<JsonFieldException>()
            .having((e) => '${e.path}', 'path', written)
            .having((e) => e.message, 'message', isNot(contains('\n')))),
        reason: name,
      );
    }
  });

  test('strictly says where the unread fields are and how many', () {
    expect(
      () => JsonObject.decode('{"q": {"x": 1, "y": 2, "a": 3}}').strictly(
          (r) => r.decoded('q', (o) => o.strictly((r) => r.integer('a')))),
      throwsA(isA<JsonFieldException>()
          .having((e) => '${e.path}', 'path', 'q')
          .having((e) => e.message, 'message',
              '`q` is not limited to the fields its decoder reads (2 more)')),
    );
  });

  test('a path through keys the code did not name is by position', () {
    expect(
      () => JsonObject.parse({
        'a': 1,
        'b': [
          {'c': DateTime(2026)},
        ],
      }),
      throwsA(isA<JsonFieldException>()
          .having((e) => '${e.path}', 'path', '{1}[0]{0}')),
    );
  });

  test('a position counts fields in sorted order, however they were sent', () {
    final sent = {'z': 1, 'b': 2, 'a': 3, 'c': 4};
    final where = JsonObject.parse(sent)!
        .decodedFields((v) => v)
        .singleWhere((f) => f.key == 'a')
        .where;
    expect(
      () => JsonObject.parse({...sent, 'a': DateTime(2026)}),
      throwsA(isA<JsonFieldException>()
          .having((e) => e.path, 'path', where)
          .having((e) => '${e.path}', 'path', '{0}')),
    );
    expect(
      () => JsonObject.parse({
        'b': {'y': 1, 'x': DateTime(2026)},
        'a': 1,
      }),
      throwsA(isA<JsonFieldException>()
          .having((e) => '${e.path}', 'path', '{1}{0}')),
    );
  });

  test('a copy too big is refused at one place, however its fields were sent',
      () {
    final big = List.filled(jsonValueCountLimit, 0);
    for (final fields in [
      {'a': 0, 'b': big},
      {'b': big, 'a': 0},
    ]) {
      expect(
        () => JsonObject.parse(fields),
        throwsA(isA<JsonFieldException>()
            .having((e) => '${e.path}', 'path', '{1}[999997]')),
      );
    }
  });

  group('valueAtKeyFromData', () {
    final json = JsonObject.decode('{"z": 1, "b": null, "a": "s"}');

    test('names the field by the position decodedFields gives it', () {
      final where =
          json.decodedFields((v) => v).singleWhere((f) => f.key == 'z').where;
      expect(json.valueAtKeyFromData('z')!.path, where);
      expect('${json.valueAtKeyFromData('z')!.path}', '{2}');
      expect(
        () => json.valueAtKeyFromData('a')!.asInteger(),
        throwsA(isA<JsonFieldException>()
            .having((e) => '${e.path}', 'path', '{0}')),
      );
    });

    test('is null for an absent key and JsonNull for a null field', () {
      expect(json.valueAtKeyFromData('q'), isNull);
      expect(json.valueAtKeyFromData('b'), isA<JsonNull>());
    });

    test('inside strictly, counts the field it read', () {
      expect(
        JsonObject.decode('{"k": 1}')
            .strictly((r) => r.valueAtKeyFromData('k')!.asInteger()),
        1,
      );
      expect(
        () => JsonObject.decode('{"k": 1, "m": 2}')
            .strictly((r) => r.valueAtKeyFromData('k')),
        throwsA(isA<JsonFieldException>()),
      );
    });

    test('a read after strictly has checked its object names no key', () {
      late RecordingJsonReader kept;
      JsonObject.decode('{"$secret": 1}').strictly((r) {
        kept = r;
        return r.valueAtKeyFromData(secret);
      });
      expect(
        () => kept.valueAtKeyFromData(secret),
        throwsA(isA<StateError>()
            .having((e) => e.message, 'message', isNot(contains(secret)))),
      );
    });
  });
}
