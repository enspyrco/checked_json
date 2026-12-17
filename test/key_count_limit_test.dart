import 'dart:convert';

import 'package:checked_json/checked_json.dart';
import 'package:test/test.dart';

/// An object read from outside names at most [jsonObjectKeyCountLimit]
/// keys, since a sender can choose keys whose hashes collide, and every map
/// of them then costs as much as the keys times each other. The limit is
/// checked before `jsonDecode` builds a map of them.
void main() {
  const limit = jsonObjectKeyCountLimit;
  const wanted = 'an object of at most $limit keys';

  /// An object of [n] keys, each holding a string written with a quote, a
  /// comma and a colon, so a scan that counts keys by those is caught out.
  String objectOf(int n) =>
      '{${[for (var i = 0; i < n; i++) '"k$i":"\\",\\"x\\":1"'].join(',')}}';

  Map<String, Object?> mapOf(int n) => {for (var i = 0; i < n; i++) 'k$i': i};

  Matcher refusedByDecodeAt(int offset) => throwsA(isA<FormatException>()
      .having((e) => e.message, 'message', 'an object of more than $limit keys')
      .having((e) => e.offset, 'offset', offset));

  Matcher refusedByParseAt(String path) => throwsA(isA<JsonFieldException>()
      .having((e) => '${e.path}', 'path', path)
      .having((e) => e.wanted, 'wanted', wanted));

  group('decode', () {
    test('takes an object of exactly the limit', () {
      expect(JsonObject.decode(objectOf(limit)), hasLength(limit));
      expect(JsonValue.decode('[${objectOf(limit)}]'), isA<JsonValue>());
    });

    test('refuses one key more, at that key', () {
      final text = objectOf(limit + 1);
      final at = text.indexOf('"k$limit"');
      expect(() => JsonObject.decode(text), refusedByDecodeAt(at));
      expect(() => JsonValue.decode(text), refusedByDecodeAt(at));
      expect(() => decodeJsonRefusingDuplicateKeysAndUnsafeIntegers(text),
          refusedByDecodeAt(at));
      expect(() => JsonObject.decodeReplacingNonInterchangeCharacters(text),
          refusedByDecodeAt(at));
    });

    test('refuses a wide object nested inside a list', () {
      final text = '{"a":[1,${objectOf(limit + 1)}]}';
      expect(() => JsonObject.decode(text),
          refusedByDecodeAt(text.indexOf('"k$limit"')));
    });

    test('counts each object on its own, and never a list', () {
      final siblings = '[${objectOf(limit)},${objectOf(limit)}]';
      expect(JsonValue.decode(siblings), isA<JsonValue>());
      final nested = '{"inner":${objectOf(limit - 1)},'
          '${objectOf(limit - 1).substring(1)}';
      expect(JsonObject.decode(nested), hasLength(limit));
      final list = '{"l":[${List.filled(10 * limit, '"k"').join(',')}]}';
      expect(JsonObject.decode(list), hasLength(1));
    });

    test(
        'refuses before jsonDecode runs, so text that is not JSON after '
        'the wide object is refused for the width', () {
      final text = '${objectOf(limit + 1)} not JSON';
      expect(() => JsonObject.decode(text),
          refusedByDecodeAt(text.indexOf('"k$limit"')));
    });
  });

  group('parse', () {
    test('takes a map of exactly the limit', () {
      expect(JsonObject.parse(mapOf(limit)), hasLength(limit));
      expect(JsonValue.parse([mapOf(limit)]), isA<JsonValue>());
    });

    test('refuses one key more, naming the object by position', () {
      expect(() => JsonObject.parse(mapOf(limit + 1)), refusedByParseAt(''));
      expect(() => JsonValue.parse({'a': mapOf(limit + 1)}),
          refusedByParseAt('{0}'));
      expect(() => JsonValue.parse([1, mapOf(limit + 1)]),
          refusedByParseAt('[1]'));
    });
  });

  // Our own code chose these keys, so no sender could have made them collide.
  test('an object built in code is not held to the limit', () {
    expect(JsonObject.of(mapOf(limit + 1)), hasLength(limit + 1));
    expect(JsonObject.of({'a': mapOf(limit + 1)}), hasLength(1));
    final mutable = MutableJsonObject(mapOf(limit));
    mutable['more'] = 1;
    expect(mutable.toJsonObject(), hasLength(limit + 1));
    expect(JsonObject.decode(jsonEncode(mapOf(limit))), hasLength(limit));
  });

  group('the value count is checked before jsonDecode runs', () {
    test('so text that is not JSON past the limit is refused for the count',
        () {
      final text = '[${List.filled(jsonValueCountLimit, '0').join(',')}] x';
      expect(
          () => JsonValue.decode(text),
          throwsA(isA<FormatException>().having((e) => e.message, 'message',
              'more than $jsonValueCountLimit values in all')));
    });
  });

  group('a key named twice is refused at its first second naming', () {
    for (final (name, text, at) in [
      (
        'when a later key sorts first',
        '{"b":1,"a":1,"a":2,"b":3}',
        '{"b":1,"a":1,'.length
      ),
      (
        'when an earlier key sorts first',
        '{"a":1,"b":1,"b":2,"a":3}',
        '{"a":1,"b":1,'.length
      ),
      ('when named three times', '{"a":1,"a":2,"a":3}', '{"a":1,'.length),
      (
        'when other keys come between',
        '{"z":1,"m":1,"c":1,"m":2}',
        '{"z":1,"m":1,"c":1,'.length
      ),
    ]) {
      test(name, () {
        expect(
            () => JsonObject.decode(text),
            throwsA(isA<FormatException>()
                .having((e) => e.message, 'message',
                    'a key named twice in one object')
                .having((e) => e.offset, 'offset', at)));
      });
    }
  });

  group('refuseDeepNestingWideObjectsAndTooManyValues on its own', () {
    test('takes the default limit, and refuses one key more', () {
      refuseDeepNestingWideObjectsAndTooManyValues(objectOf(limit));
      final text = objectOf(limit + 1);
      expect(() => refuseDeepNestingWideObjectsAndTooManyValues(text),
          refusedByDecodeAt(text.indexOf('"k$limit"')));
    });

    test("holds to the caller's limit", () {
      refuseDeepNestingWideObjectsAndTooManyValues(objectOf(3),
          keyCountLimit: 3);
      final text = objectOf(4);
      expect(
          () => refuseDeepNestingWideObjectsAndTooManyValues(text,
              keyCountLimit: 3),
          throwsA(isA<FormatException>()
              .having(
                  (e) => e.message, 'message', 'an object of more than 3 keys')
              .having((e) => e.offset, 'offset', text.indexOf('"k3"'))));
    });

    test('refuses nesting and values past their limits', () {
      expect(
          () => refuseDeepNestingWideObjectsAndTooManyValues(
              '[' * (jsonObjectNestingLimit + 1)),
          throwsFormatException);
      expect(
          () => refuseDeepNestingWideObjectsAndTooManyValues(
              '[${List.filled(jsonValueCountLimit, '0').join(',')}]'),
          throwsFormatException);
    });
  });
}
