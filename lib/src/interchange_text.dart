/// The text a JSON string may hold, as I-JSON (RFC 7493), which RFC 8785
/// builds on, allows it. The decoder, the object doors and
/// [replaceNonInterchangeCharacters] all find a character it refuses through
/// [_nextRefused], so the rule lives once.
library;

/// Whether every character of [s] is one I-JSON allows: no lone surrogate
/// (half of a UTF-16 pair with no other half, which UTF-8 cannot write and
/// `utf8.encode` turns into U+FFFD, so `"\uDEAD"` and `"�"` would hash the
/// same) and no noncharacter (U+FDD0 to U+FDEF, and the last two code points
/// of each plane, U+FFFE and U+FFFF up to U+10FFFE and U+10FFFF).
bool isInterchangeText(String s) => _nextRefused(s, 0) == null;

/// [text] with each character [isInterchangeText] refuses replaced by
/// U+FFFD, the replacement character: a lone surrogate, or a noncharacter,
/// one U+FFFD for each even when it takes two code units. The result always
/// passes [isInterchangeText], and text with nothing to replace is returned
/// as it is.
///
/// For text that records something already done (a program's output, a
/// file that was read, a response that came back), which must be kept even
/// where it cannot be stored as it is. Of checked_json's doors, only the
/// `decodeReplacingNonInterchangeCharacters` ones call it; every other door
/// refuses such text, so replacing is always the caller's choice, made by
/// name.
String replaceNonInterchangeCharacters(String text) {
  var refused = _nextRefused(text, 0);
  if (refused == null) return text;
  final out = StringBuffer();
  var copiedTo = 0;
  while (refused != null) {
    final (:at, :length) = refused;
    out
      ..write(text.substring(copiedTo, at))
      ..writeCharCode(_replacementCharacter);
    copiedTo = at + length;
    refused = _nextRefused(text, copiedTo);
  }
  return (out..write(text.substring(copiedTo))).toString();
}

/// Where the first character of [s] from code unit [from] that I-JSON
/// refuses starts, and how many code units it takes; null when there is
/// none.
({int at, int length})? _nextRefused(String s, int from) {
  for (var i = from; i < s.length; i++) {
    final unit = s.codeUnitAt(i);
    final int point;
    final int length;
    if (unit < _highSurrogates) {
      (point, length) = (unit, 1);
    } else if (unit < _lowSurrogates) {
      final low = i + 1 < s.length ? s.codeUnitAt(i + 1) : 0;
      if (low < _lowSurrogates || low >= _surrogatesEnd) {
        return (at: i, length: 1);
      }
      point =
          0x10000 + ((unit - _highSurrogates) << 10) + (low - _lowSurrogates);
      length = 2;
    } else if (unit < _surrogatesEnd) {
      return (at: i, length: 1);
    } else {
      (point, length) = (unit, 1);
    }
    if (point >= 0xFDD0 && point <= 0xFDEF || point & 0xFFFE == 0xFFFE) {
      return (at: i, length: length);
    }
    i += length - 1;
  }
  return null;
}

/// What a `JsonFieldException` refusing a string [isInterchangeText] is
/// false for says it should have been.
const interchangeTextWanted = 'text with no lone surrogate or noncharacter';

/// What a `JsonFieldException` refusing a key [isInterchangeText] is false
/// for says its field should have been.
const interchangeNameWanted =
    'a field named in text with no lone surrogate or noncharacter';

const _highSurrogates = 0xD800;
const _lowSurrogates = 0xDC00;
const _surrogatesEnd = 0xE000;
const _replacementCharacter = 0xFFFD;
