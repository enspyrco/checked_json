import 'package:checked_json/checked_json.dart';
import 'package:test/test.dart';

/// Received JSON that records something already done is kept, with U+FFFD
/// in place of each character I-JSON refuses, whether the text wrote it
/// plainly or as an escape; everything else is refused as decode refuses it.
void main() {
  // Built from code units, so no escape in this file is read by a tool or
  // the compiler as anything but what it is.
  String units(List<int> u) => String.fromCharCodes(u);
  final backslash = String.fromCharCode(0x5C);
  final fffd = String.fromCharCode(0xFFFD);

  /// [s] as a JSON string literal with every code unit escaped.
  String escaped(String s) => '"${[
        for (final c in s.codeUnits)
          '${backslash}u${c.toRadixString(16).padLeft(4, '0')}',
      ].join()}"';

  final bad = <String, String>{
    'a lone high surrogate': units([0xD83D]),
    'a lone low surrogate': units([0xDE00]),
    'a high surrogate followed by a letter': units([0xD83D, 0x61]),
    'a pair in the wrong order': units([0xDE00, 0xD83D]),
    'U+FDD0': units([0xFDD0]),
    'U+FFFF': units([0xFFFF]),
    'U+10FFFF, as a pair': units([0xDBFF, 0xDFFF]),
  };

  JsonObject decode(String text) =>
      JsonObject.decodeReplacingNonInterchangeCharacters(text);

  for (final MapEntry(key: what, value: s) in bad.entries) {
    final want = replaceNonInterchangeCharacters(s);
    group('$what is replaced', () {
      for (final (how, literal) in [
        ('escaped', escaped(s)),
        ('written plainly', '"$s"'),
      ]) {
        test('$how, as a value, a key and a list element', () {
          final o = decode('{"v": $literal, $literal: 1, "l": [$literal]}');
          expect(o.string('v').codeUnits, want.codeUnits);
          expect(
              o.keys.map((k) => k.codeUnits), contains(equals(want.codeUnits)));
          expect(o.strings('l').single.codeUnits, want.codeUnits);
          expect(o.values.whereType<String>().every(isInterchangeText), isTrue);
          expect(o.keys.every(isInterchangeText), isTrue);
        });
      }

      test('by JsonValue too, at the top', () {
        final v = JsonValue.decodeReplacingNonInterchangeCharacters(
            '[${escaped(s)}]');
        expect(v.asList().single.asString().codeUnits, want.codeUnits);
      });

      test('and still refused by decode', () {
        expect(() => JsonObject.decode('{"v": ${escaped(s)}}'),
            throwsA(isA<FormatException>()));
      });
    });
  }

  test('a good pair written as two escapes comes through unchanged', () {
    final smile = units([0xD83D, 0xDE00]);
    expect(decode('{"v": ${escaped(smile)}}').string('v'), smile);
  });

  test('text with nothing to replace decodes as decode decodes it', () {
    const text = '{"a": [1, 2.5, "x", null, true, {"b": "c"}]}';
    expect(decode(text), JsonObject.decode(text));
  });

  group('two keys the same once replaced', () {
    Matcher refusedAsCreated(int offset) => throwsA(
        isA<FormatException>().having((e) => e.offset, 'offset', offset).having(
            (e) => e.message,
            'message',
            'a key named twice in one object once its lone surrogates and '
                'noncharacters are replaced'));

    test('are refused, two bad characters alike', () {
      expect(() => decode('{"a${backslash}ufdd0": 1, "a${backslash}ufdef": 2}'),
          refusedAsCreated(15));
    });

    test('are refused, a bad character and a written U+FFFD', () {
      expect(() => decode('{"a$fffd": 1, "a${backslash}uffff": 2}'),
          refusedAsCreated(10));
    });

    test('are refused, a written U+FFFD after a bad character', () {
      expect(() => decode('{"a${backslash}uffff": 1, "a$fffd": 2}'),
          refusedAsCreated(15));
    });

    test('written the same twice, are a plain duplicate', () {
      expect(
          () => decode('{"a${backslash}uffff": 1, "a${backslash}uffff": 2}'),
          throwsA(isA<FormatException>().having(
              (e) => e.message, 'message', 'a key named twice in one object')));
    });

    test('in different objects are not', () {
      final o = decode('{"x": {"a${backslash}ufdd0": 1}, '
          '"y": {"a${backslash}ufdef": 2}}');
      expect(o.object('x').keys.single, 'a$fffd');
      expect(o.object('y').keys.single, 'a$fffd');
    });
  });

  group('everything else is still refused', () {
    final cases = {
      'a real duplicate key': '{"a": 1, "a": 2}',
      'an unsafe integer': '{"a": 9007199254740993}',
      'a number too large for a double': '{"a": 1e400}',
      'a whole number from 2^53 to 1e21': '{"a": 9007199254740993.0}',
      'nesting too deep': '{"a": ${'[' * 600}${']' * 600}}',
      'not an object': '["${backslash}ufdd0"]',
      'not JSON': '{"a": ',
    };
    for (final MapEntry(key: what, value: text) in cases.entries) {
      test(what, () {
        expect(() => decode(text), throwsA(isA<FormatException>()));
      });
    }
  });

  test('a 64-bit id read as its digits beside a replaced string', () {
    final o = JsonObject.decodeReplacingNonInterchangeCharacters(
        '{"id": 9007199254740993, "s": "${backslash}ufdd0"}',
        integerFieldsAsStrings: {'id'});
    expect(o.string('id'), '9007199254740993');
    expect(o.string('s'), fffd);
  });
}
