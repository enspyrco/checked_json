import 'package:checked_json/checked_json.dart';
import 'package:test/test.dart';

/// Every door refuses a string, key or value, holding a lone surrogate or a
/// noncharacter, as I-JSON (RFC 7493) requires and RFC 8785 builds on.
void main() {
  // Built from code units, so no escape in this file is read by a tool or
  // the compiler as anything but what it is.
  final refused = <String, String>{
    'a lone high surrogate': String.fromCharCode(0xD83D),
    'a lone low surrogate': String.fromCharCode(0xDE00),
    'a high surrogate followed by a letter':
        String.fromCharCodes([0xD83D, 0x61]),
    'a pair in the wrong order': String.fromCharCodes([0xDE00, 0xD83D]),
    'U+FDD0': String.fromCharCode(0xFDD0),
    'U+FDEF': String.fromCharCode(0xFDEF),
    'U+FFFE': String.fromCharCode(0xFFFE),
    'U+FFFF': String.fromCharCode(0xFFFF),
    'U+1FFFF, as a pair': String.fromCharCodes([0xD83F, 0xDFFF]),
    'U+10FFFF, as a pair': String.fromCharCodes([0xDBFF, 0xDFFF]),
  };
  final accepted = <String, String>{
    'nothing': '',
    'U+FDCF, just below the noncharacters': String.fromCharCode(0xFDCF),
    'U+FDF0, just above them': String.fromCharCode(0xFDF0),
    'U+FFFD, the replacement character': String.fromCharCode(0xFFFD),
    'U+1F600, a whole pair': String.fromCharCodes([0xD83D, 0xDE00]),
    'U+10FFFD, the last character': String.fromCharCodes([0xDBFF, 0xDFFD]),
  };

  final backslash = String.fromCharCode(0x5C);

  /// [s] as a JSON string literal with every code unit escaped.
  String escaped(String s) => '"${[
        for (final c in s.codeUnits)
          '${backslash}u${c.toRadixString(16).padLeft(4, '0')}',
      ].join()}"';

  Matcher refusedAt(String path, String wanted) =>
      throwsA(isA<JsonFieldException>()
          .having((e) => '${e.path}', 'path', path)
          .having((e) => e.wanted, 'wanted', wanted));

  Matcher refusedAtOffset(int offset) => throwsA(isA<FormatException>()
      .having((e) => e.offset, 'offset', offset)
      .having((e) => e.message, 'message',
          'a string with a lone surrogate or a noncharacter'));

  const textWanted = 'text with no lone surrogate or noncharacter';
  const nameWanted =
      'a field named in text with no lone surrogate or noncharacter';

  for (final MapEntry(key: what, value: s) in refused.entries) {
    group('$what is refused', () {
      test('by decode, escaped, as a value and as a key', () {
        expect(() => JsonObject.decode('{"a": ${escaped(s)}}'),
            refusedAtOffset(6));
        expect(() => JsonObject.decode('{"a": 1, ${escaped(s)}: 1}'),
            refusedAtOffset(9));
      });

      test('by decode, written plainly in the text', () {
        expect(() => JsonObject.decode('{"a": "$s"}'), refusedAtOffset(6));
        expect(() => JsonObject.decode('{"$s": 1}'), refusedAtOffset(1));
      });

      test('by the decoder for JSON of any kind, inside a list', () {
        expect(
            () => decodeJsonRefusingDuplicateKeysAndUnsafeIntegers(
                '[1, ${escaped(s)}]'),
            refusedAtOffset(4));
      });

      test('by of, naming the field, at any depth', () {
        expect(() => JsonObject.of({'a': s}), refusedAt('a', textWanted));
        expect(
            () => JsonObject.of({
                  'a': [
                    {'b': s},
                  ],
                }),
            refusedAt('a[0].b', textWanted));
        expect(() => JsonObject.of({s: 1}),
            refusedAt(_quotedEscapes(s), nameWanted));
        expect(
            () => JsonObject.of({
                  'a': {s: 1},
                }),
            refusedAt('a.${_quotedEscapes(s)}', nameWanted));
      });

      test('by parse, naming the field by position only', () {
        expect(() => JsonObject.parse({'a': 1, 'b': s}),
            refusedAt('{1}', textWanted));
        expect(() => JsonObject.parse({'a': 1, s: 1}),
            refusedAt('{1}', nameWanted));
        expect(
            () => JsonObject.parse({
                  'a': {s: 1},
                }),
            refusedAt('{0}{0}', nameWanted));
      });

      test('by withFields', () {
        expect(() => JsonObject.empty.withFields({'a': s}),
            refusedAt('a', textWanted));
        expect(() => JsonObject.empty.withFields({s: 1}),
            refusedAt(_quotedEscapes(s), nameWanted));
      });

      test('by MutableJsonObject, as a value and as a key', () {
        final m = MutableJsonObject();
        expect(() => m['a'] = s, refusedAt('a', textWanted));
        expect(() => m[s] = 1, refusedAt(_quotedEscapes(s), nameWanted));
        expect(m, isEmpty);
      });
    });
  }

  for (final MapEntry(key: what, value: s) in accepted.entries) {
    test('$what is accepted by every door, as a value and as a key', () {
      final want = JsonObject.of({'v': s, s: 1});
      expect(want['v'], s);
      expect(JsonObject.parse({'v': s, s: 1}), want);
      expect(JsonObject.decode('{"v": ${escaped(s)}, ${escaped(s)}: 1}'), want);
      expect(JsonObject.decode('{"v": "$s", "$s": 1}'), want);
      expect(JsonObject.empty.withFields({'v': s, s: 1}), want);
      expect(
          (MutableJsonObject()
                ..['v'] = s
                ..[s] = 1)
              .toJsonObject(),
          want);
    });
  }
}

/// [name] as a path writes a name it quotes: every code unit outside
/// printable ASCII as a `\u` escape.
String _quotedEscapes(String name) => '"${[
      for (final c in name.codeUnits)
        c >= 0x20 && c < 0x7F
            ? String.fromCharCode(c)
            : '${String.fromCharCode(0x5C)}u${c.toRadixString(16).padLeft(4, '0')}',
    ].join()}"';
