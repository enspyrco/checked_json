/// The text a JSON string may hold, as I-JSON (RFC 7493), which RFC 8785
/// builds on, allows it. Not exported: the decoder and the object doors both
/// use it, so the rule lives once.
library;

/// Whether every character of [s] is one I-JSON allows: no lone surrogate
/// (half of a UTF-16 pair with no other half, which UTF-8 cannot write and
/// `utf8.encode` turns into U+FFFD, so `"\uDEAD"` and `"�"` would hash the
/// same) and no noncharacter (U+FDD0 to U+FDEF, and the last two code points
/// of each plane, U+FFFE and U+FFFF up to U+10FFFE and U+10FFFF).
bool isInterchangeText(String s) {
  for (var i = 0; i < s.length; i++) {
    final unit = s.codeUnitAt(i);
    final int point;
    if (unit < _highSurrogates) {
      point = unit;
    } else if (unit < _lowSurrogates) {
      final low = i + 1 < s.length ? s.codeUnitAt(i + 1) : 0;
      if (low < _lowSurrogates || low >= _surrogatesEnd) return false;
      point =
          0x10000 + ((unit - _highSurrogates) << 10) + (low - _lowSurrogates);
      i++;
    } else if (unit < _surrogatesEnd) {
      return false;
    } else {
      point = unit;
    }
    if (point >= 0xFDD0 && point <= 0xFDEF || point & 0xFFFE == 0xFFFE) {
      return false;
    }
  }
  return true;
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
