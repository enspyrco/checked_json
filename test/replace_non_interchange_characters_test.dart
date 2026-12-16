import 'dart:math';

import 'package:checked_json/checked_json.dart';
import 'package:test/test.dart';

/// Text recording something already done is kept by replacing each
/// character I-JSON refuses with U+FFFD, by the rule every door refuses by.
void main() {
  // Built from code units, so no escape in this file is read by a tool or
  // the compiler as anything but what it is.
  final fffd = String.fromCharCode(0xFFFD);
  String units(List<int> u) => String.fromCharCodes(u);

  final replaced = <String, (String, String)>{
    'a lone high surrogate': (units([0x61, 0xD83D, 0x62]), 'a${fffd}b'),
    'a lone high surrogate at the end': (units([0x61, 0xD83D]), 'a$fffd'),
    'a lone low surrogate': (units([0xDE00]), fffd),
    'a high surrogate followed by a letter': (
      units([0xD83D, 0x61]),
      '${fffd}a'
    ),
    'a pair in the wrong order': (units([0xDE00, 0xD83D]), '$fffd$fffd'),
    'U+FDD0 and U+FDEF': (units([0xFDD0, 0x78, 0xFDEF]), '${fffd}x$fffd'),
    'U+FFFE and U+FFFF': (units([0xFFFE, 0xFFFF]), '$fffd$fffd'),
    'U+1FFFF, a pair, as one': (units([0xD83F, 0xDFFF]), fffd),
    'U+10FFFF, a pair, as one': (units([0xDBFF, 0xDFFF, 0x7A]), '${fffd}z'),
    'a good pair kept beside a bad one': (
      units([0xD83D, 0xDE00, 0xDE00]),
      '${units([0xD83D, 0xDE00])}$fffd'
    ),
  };

  for (final MapEntry(key: what, value: (text, want)) in replaced.entries) {
    test('$what is replaced, and the result passes the rule', () {
      expect(isInterchangeText(text), isFalse);
      final out = replaceNonInterchangeCharacters(text);
      expect(out.codeUnits, want.codeUnits);
      expect(isInterchangeText(out), isTrue);
      expect(JsonObject.of({'s': out}).string('s'), out);
    });
  }

  test('text with nothing to replace is returned as it is', () {
    for (final text in [
      '',
      'plain',
      fffd,
      units([0xD83D, 0xDE00]),
      units([0xFDCF, 0xFDF0, 0xDBFF, 0xDFFD]),
    ]) {
      expect(identical(replaceNonInterchangeCharacters(text), text), isTrue);
    }
  });

  // A second statement of the rule, by code point rather than code unit,
  // so the scanner the doors share is checked against something it did not
  // write.
  bool refusedPoint(int p) =>
      (p >= 0xD800 && p <= 0xDFFF) ||
      (p >= 0xFDD0 && p <= 0xFDEF) ||
      p & 0xFFFE == 0xFFFE;

  test('agrees with the rule on random text, character by character', () {
    final random = Random(17);
    const pool = [
      0x61, 0xD83D, 0xDE00, 0xDBFF, 0xDFFF, 0xDFFD, 0xD83F, 0xFDD0, //
      0xFDEF, 0xFDCF, 0xFFFE, 0xFFFF, 0xFFFD, 0xE000,
    ];
    for (var n = 0; n < 2000; n++) {
      final text = units([
        for (var i = random.nextInt(8); i > 0; i--)
          pool[random.nextInt(pool.length)],
      ]);
      final want = String.fromCharCodes([
        for (final p in text.runes) refusedPoint(p) ? 0xFFFD : p,
      ]);
      final out = replaceNonInterchangeCharacters(text);
      expect(out.codeUnits, want.codeUnits, reason: '${text.codeUnits}');
      expect(isInterchangeText(text), out == text, reason: '${text.codeUnits}');
      expect(isInterchangeText(out), isTrue);
    }
  });

  test('no door replaces: each still refuses', () {
    final lone = units([0xD83D]);
    expect(
        () => JsonObject.of({'s': lone}), throwsA(isA<JsonFieldException>()));
    expect(() => JsonObject.decode('{"s": "$lone"}'),
        throwsA(isA<FormatException>()));
  });
}
