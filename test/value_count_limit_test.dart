import 'dart:convert';

import 'package:checked_json/checked_json.dart';
import 'package:test/test.dart';

/// No JSON value stands for more than [jsonValueCountLimit] values, counted
/// at every place each appears, so a Dart value that holds one list or
/// object at many places is refused rather than copied, encoded, compared
/// or hashed without end.
void main() {
  const wanted = 'within $jsonValueCountLimit values in all';

  Matcher refusedAt(String path) => throwsA(isA<JsonFieldException>()
      .having((e) => '${e.path}', 'path', path)
      .having((e) => e.wanted, 'wanted', wanted));

  final refusedByDecode = throwsA(isA<FormatException>().having(
      (e) => e.message,
      'message',
      'more than $jsonValueCountLimit values in all'));

  /// Text whose value is an object of exactly 10 + [zeros] values, with one
  /// of every kind in it: the object, a string, true, false, null, a number
  /// with an exponent, an empty object, a list holding an empty list (2),
  /// and a list holding [zeros] zeros. Keys are not values.
  String mixedOf(int zeros) => '{"k":"s","t":true,"f":false,"n":null,'
      '"x":-1.5e3,"o":{},"l":[[]],"zeros":[${List.filled(zeros, '0').join(',')}]}';

  group('exactly the limit is accepted and one more refused', () {
    final atLimit = mixedOf(jsonValueCountLimit - 10);
    final overLimit = mixedOf(jsonValueCountLimit - 9);

    test('by decode, counting every kind of value once', () {
      expect(JsonObject.decode(atLimit), hasLength(8));
      expect(() => JsonObject.decode(overLimit), refusedByDecode);
      expect(() => JsonValue.decode(overLimit), refusedByDecode);
    });

    test('by the doors that copy, counting as decode counts', () {
      final atLimitMap = jsonDecode(atLimit)
          as Map<String, Object?>; // cast-ok: jsonDecode of object text
      final overLimitMap = jsonDecode(overLimit)
          as Map<String, Object?>; // cast-ok: jsonDecode of object text
      expect(JsonObject.parse(atLimitMap), isNotNull);
      expect(JsonObject.of(atLimitMap), hasLength(8));
      expect(JsonValue.parse(atLimitMap), isA<JsonObject>());
      expect(() => JsonObject.parse(overLimitMap), refusedAt('{7}[999990]'));
      expect(() => JsonObject.of(overLimitMap), refusedAt('zeros[999990]'));
      expect(() => JsonValue.parse(overLimitMap), refusedAt('{7}[999990]'));
    });
  });

  group('a value holding one list at many places', () {
    // The case reported against 0.6.0: about ten million values copied
    // from one hundred thousand.
    test('is refused by parse where the count passes the limit', () {
      final group = [
        for (var i = 0; i < 99; i++) [for (var j = 0; j < 99; j++) j],
      ];
      final shared = [for (var i = 0; i < 1000; i++) group];
      expect(() => JsonValue.parse(shared), throwsA(isA<JsonFieldException>()));
    });

    // Each level holds the one below twice, so sixty levels stand for 2^60
    // values: without a count, the copy would never end.
    test('doubling sixty levels deep is refused by every copying door', () {
      Object? x = 0;
      for (var i = 0; i < 60; i++) {
        x = [x, x];
      }
      expect(() => JsonValue.parse(x), throwsA(isA<JsonFieldException>()));
      expect(() => JsonObject.of({'x': x}), throwsA(isA<JsonFieldException>()));
      expect(
          () => JsonObject.parse({'x': x}), throwsA(isA<JsonFieldException>()));
      expect(() => MutableJsonObject()['x'] = x,
          throwsA(isA<JsonFieldException>()));
    });
  });

  group('an object holding one JsonObject at many places', () {
    // Kept as it is, a JsonObject costs nothing to hold twice, but stands
    // for its values at each place, as jsonEncode, == and hashCode walk it.
    test('is refused once it would stand for more than the limit', () {
      var o = JsonObject.of({'v': 0});
      var levels = 0;
      expect(() {
        for (; levels < 60; levels++) {
          o = JsonObject.of({'a': o, 'b': o});
        }
      }, refusedAt('b'));
      // 2 values at first and 2n + 1 for each level, 3 * 2^n - 1 after n:
      // 786,431 after 18, so the 19th, at twice that and one, is refused.
      expect(levels, 18);
      expect(jsonEncode(o).length, lessThan(30000000));
    });

    test('by merge, withFields and toJsonObject too', () {
      final half = JsonObject.of({
        'l': List.filled(jsonValueCountLimit ~/ 2, 0),
      });
      expect(
          () => JsonObject.merge([half, half.withFields({})]), returnsNormally);
      expect(() => JsonObject.of({'a': half}).withFields({'b': half}),
          refusedAt(''));
      expect(
          () => JsonObject.merge([
                JsonObject.of({'a': half}),
                JsonObject.of({'b': half}),
              ]),
          refusedAt(''));
      final m = MutableJsonObject()
        ..['a'] = half
        ..['b'] = half;
      expect(m.toJsonObject, refusedAt(''));
    });
  });
}
