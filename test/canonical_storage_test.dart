import 'dart:convert';

import 'package:checked_json/checked_json.dart';
import 'package:test/test.dart';

/// A JsonObject holds only the RFC 8785 (JSON Canonicalization) form of its
/// fields, so plain `jsonEncode` writes the canonical bytes: keys sorted by
/// UTF-16 code unit, a whole number under 2^53 written with no `.0`.
void main() {
  group('keys are held in RFC 8785 order', () {
    test('by the doors that build an object', () {
      const sorted = '{"a":2,"b":1}';
      expect(jsonEncode(JsonObject.of({'b': 1, 'a': 2})), sorted);
      expect(jsonEncode(JsonObject.parse({'b': 1, 'a': 2})), sorted);
      expect(jsonEncode(JsonObject.decode('{"b":1,"a":2}')), sorted);
      expect(jsonEncode(JsonObject.of({'b': 1}).withFields({'a': 2})), sorted);
      expect(
          jsonEncode(JsonObject.merge([
            JsonObject.of({'b': 1}),
            JsonObject.of({'a': 2}),
          ])),
          sorted);
      expect(
          jsonEncode((MutableJsonObject()
                ..['b'] = 1
                ..['a'] = 2)
              .toJsonObject()),
          sorted);
    });

    test('all the way down, through objects and lists', () {
      expect(jsonEncode(JsonObject.decode('{"z":{"y":1,"x":[{"q":1,"p":2}]}}')),
          '{"z":{"x":[{"p":2,"q":1}],"y":1}}');
    });

    // RFC 8785 section 3.2.3's own example. A key holding U+1F600 is the
    // surrogate pair D83D DE00, so it sorts before U+FB33, which a sort by
    // code point would put first. Keys are built from code units.
    test('by UTF-16 code unit, as RFC 8785 section 3.2.3 sorts', () {
      final euro = String.fromCharCode(0x20ac);
      final cr = String.fromCharCode(0x0d);
      final fb33 = String.fromCharCode(0xfb33);
      final emoji = String.fromCharCodes([0xd83d, 0xde00]);
      final c80 = String.fromCharCode(0x80);
      final oUmlaut = String.fromCharCode(0xf6);
      final o = JsonObject.of({
        euro: 'Euro Sign',
        cr: 'Carriage Return',
        fb33: 'Hebrew Letter Dalet With Dagesh',
        '1': 'One',
        emoji: 'Emoji: Grinning Face',
        c80: 'Control',
        oUmlaut: 'Latin Small Letter O With Diaeresis',
      });
      expect(o.keys, [cr, '1', c80, oUmlaut, euro, emoji, fb33]);
    });

    test('an object built in order is held as it is', () {
      final o = JsonObject.of({'a': 1, 'b': 2});
      expect(o.keys, ['a', 'b']);
    });

    test('equality still ignores the order fields were written in', () {
      expect(JsonObject.of({'b': 1, 'a': 2}), JsonObject.of({'a': 2, 'b': 1}));
    });

    test('decodedFields counts positions in that order', () {
      final table = JsonObject.decode('{"b":"x","a":1}');
      expect(
          () => table.decodedFields((v) => v.asNumber()),
          throwsA(isA<JsonFieldException>()
              .having((e) => '${e.path}', 'path', '{1}')));
    });
  });

  group('a number is held in the one form RFC 8785 writes', () {
    // jsonEncode already writes these as RFC 8785 does; measured against
    // JavaScript's JSON.stringify, which RFC 8785 follows.
    test('a fraction, and a whole number from 1e21, as they are', () {
      for (final (n, written) in [
        (0.1, '0.1'),
        (1e-7, '1e-7'),
        (0.000025, '0.000025'),
        (5e-324, '5e-324'),
        (1.5e300, '1.5e+300'),
        (1.7976931348623157e308, '1.7976931348623157e+308'),
        (1e21, '1e+21'),
        (-1e21, '-1e+21'),
      ]) {
        expect(jsonEncode(JsonObject.of({'n': n})), '{"n":$written}',
            reason: written);
        expect(
            jsonEncode(JsonObject.decode('{"n":$written}')), '{"n":$written}',
            reason: written);
      }
    });

    test('a whole double under 2^53 as the int it equals', () {
      for (final (n, written) in [
        (1.0, '1'),
        (-0.0, '0'),
        (0.0, '0'),
        (9007199254740991.0, '9007199254740991'),
        (-9007199254740991.0, '-9007199254740991'),
      ]) {
        expect(jsonEncode(JsonObject.of({'n': n})), '{"n":$written}',
            reason: '$n');
      }
      expect(jsonEncode(JsonObject.decode('{"a":1.0,"b":-0.0,"c":2e3}')),
          '{"a":1,"b":0,"c":2000}');
    });

    test('inside lists and at the top of a JsonValue', () {
      expect(
          jsonEncode(JsonObject.of({
            'l': [1.0, 2.5, -0.0]
          })),
          '{"l":[1,2.5,0]}');
      expect(jsonEncode(JsonValue.decode('[1.0,{"b":2.0,"a":0.5}]')),
          '[1,{"a":0.5,"b":2}]');
      expect(jsonEncode(JsonValue.decode('3.0')), '3');
      expect(jsonEncode(JsonValue.parse(3.0)), '3');
    });

    test('a whole number from 2^53 to 1e21 is refused, built or decoded', () {
      for (final n in [9007199254740992.0, -9007199254740992.0, 1e16, 1e20]) {
        expect(
            () => JsonObject.of({'n': n}), throwsA(isA<JsonFieldException>()),
            reason: '$n');
      }
      for (final text in [
        '9007199254740993.0',
        '9007199254740992.0',
        '1e16',
        '100000000000000000000.0',
        '-1e20',
      ]) {
        expect(() => JsonObject.decode('{"n":$text}'),
            throwsA(isA<FormatException>()),
            reason: text);
      }
    });

    test('the readers still read what was written', () {
      final o = JsonObject.decode('{"i":2.0,"f":2.5}');
      expect(o.integer('i'), 2);
      expect(o.number('i'), 2);
      expect(o.number('f'), 2.5);
    });
  });

  // Strings needed no change: jsonEncode escapes as RFC 8785 does, with a
  // short escape for \b \t \n \f \r and lowercase \u00xx for every other
  // control character.
  test('a string is written as RFC 8785 writes it', () {
    final controls = String.fromCharCodes([for (var c = 0; c < 0x20; c++) c]);
    const short = {8: 'b', 9: 't', 10: 'n', 12: 'f', 13: 'r'};
    final expected = [
      for (var c = 0; c < 0x20; c++)
        switch (short[c]) {
          final s? => '\\$s',
          null => '\\u00${c.toRadixString(16).padLeft(2, '0')}',
        },
    ].join();
    expect(jsonEncode(JsonObject.of({'s': controls})), '{"s":"$expected"}');
    expect(jsonEncode(JsonObject.of({'s': r'"\/'})), r'{"s":"\"\\/"}');
  });
}
