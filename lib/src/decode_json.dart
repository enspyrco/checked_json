import 'dart:convert';

import 'canonical_number.dart';
import 'interchange_text.dart';

/// The most objects and lists one inside another, counting the outermost:
/// `{"a": [{}]}` is 3 deep. [decodeJsonRefusingDuplicateKeysAndUnsafeIntegers]
/// and every way into a `JsonObject` refuse anything deeper with a
/// [FormatException], since walking it (in a copy, in `jsonEncode`, in `==`,
/// in a recursive `fromJson`) would run out of stack with a
/// `StackOverflowError`, which `on FormatException` does not catch.
/// `jsonEncode` itself runs out somewhere between 1,000 and 5,000 levels.
const jsonObjectNestingLimit = 512;

/// The most values one JSON value may stand for, counting itself and every
/// value inside, at every place it appears: `{"a": [1, 2]}` is 4.
/// [decodeJsonRefusingDuplicateKeysAndUnsafeIntegers] and every way into a
/// `JsonObject` refuse more with a [FormatException]. Text cannot say one
/// value twice, but a Dart value can hold one list or `JsonObject` at many
/// places, and each level that holds the one below twice doubles what it
/// stands for: sixty such levels, far inside [jsonObjectNestingLimit], stand
/// for more values than `jsonEncode`, `==` or `hashCode` could ever walk.
const jsonValueCountLimit = 1000000;

/// The most keys one object read from outside may name.
/// [decodeJsonRefusingDuplicateKeysAndUnsafeIntegers], `JsonObject.parse`
/// and `JsonValue.parse` refuse more with a [FormatException]. Dart's string
/// hash is the same in every run, and it reads a string one code unit at a
/// time, so in a fraction of a second a sender can build hundreds of keys
/// with one identical hash, after any beginning they like. Each such key
/// costs as much as all the keys before it. Held to this many, the worst
/// object costs a few times an ordinary one, since comparing keys is much
/// faster than parsing them. An object built with `JsonObject.of` or `MutableJsonObject` is not held
/// to it, and neither is `JsonObject.merge` or `withFields`: a caller who
/// merges objects read from outside makes one map of keys senders chose.
const jsonObjectKeyCountLimit = 512;

/// [text] decoded as any JSON value, as `jsonDecode` decodes it, except that
/// these kinds of text are a [FormatException] instead:
///
/// - An object naming the same key twice, which `jsonDecode` keeps only the
///   last value of. Two keys are the same when they are the same once
///   unescaped, so `a` written plainly and `a` written as a `\u` escape of
///   its code (0061) collide. The same key in two different objects is fine.
/// - An integer written without a fraction or exponent whose size is past
///   2^53 - 1 (JavaScript's `Number.MAX_SAFE_INTEGER`). A web build reads it
///   as the nearest double, so `9007199254740993` comes out one less there
///   than on the VM.
/// - A number too large for a double (`1e400`), which `jsonDecode` reads as
///   infinity.
/// - A number written as a fraction whose nearest double is whole
///   (`2.0000000000000001`, `1e-400`), which an integer read would take as
///   that whole number. Text written whole (`2.0`, `1.5e1`) is read.
/// - A string, key or value, holding a lone surrogate (`"\uDEAD"`, half of
///   a UTF-16 pair with no other half) or a noncharacter (`"\uFFFF"`),
///   which I-JSON (RFC 7493) forbids, escaped or not.
/// - Objects and lists nested more than [jsonObjectNestingLimit] deep, which
///   would end the program with a `StackOverflowError` in the first thing
///   that walks them. Every way into a `JsonObject` refuses the same.
/// - More than [jsonValueCountLimit] values in all, refused where the count
///   passes it. Every way into a `JsonObject` refuses the same.
/// - An object naming more than [jsonObjectKeyCountLimit] keys, refused at
///   the first key past it. `JsonObject.parse` and `JsonValue.parse` refuse
///   the same.
///
/// A number written with a `.` or an exponent is a double, and is rounded to
/// the nearest one as `jsonDecode` rounds it, the same on every platform:
/// `9007199254740993.0` decodes as `9007199254740992.0`, and digits past a
/// double's precision are dropped unless dropping them leaves a whole number
/// (above).
///
/// For wire text whose kind is not known until it is looked at, such as a
/// list of objects:
/// `JsonObject.parse(decodeJsonRefusingDuplicateKeysAndUnsafeIntegers(text))`
/// where `JsonObject.parse(jsonDecode(text))` would drop a duplicate's value
/// without a word.
///
/// A field named in [integerFieldsAsStrings], at any depth, whose value is
/// written as an integer comes back as a string of exactly the digits
/// written, whatever its size: `{"id": 3856380378147192832}` with `{'id'}`
/// gives `{'id': '3856380378147192832'}` on every platform, where a web
/// build would round the number. Such a field is a string even when it is
/// small, so its type never depends on its size. This is for an id an API
/// writes as a 64-bit number. Only the field's own value is read this way,
/// not the elements of a list it holds, and a value written with a fraction
/// or exponent stays a number.
Object? decodeJsonRefusingDuplicateKeysAndUnsafeIntegers(
  String text, {
  Set<String> integerFieldsAsStrings = const {},
}) =>
    decodeCheckedJson(text, integerFieldsAsStrings, replacing: false);

/// [text] decoded as [decodeJsonRefusingDuplicateKeysAndUnsafeIntegers]
/// decodes it, except that when [replacing], a string, key or value, that
/// is not [isInterchangeText] has each such character replaced by U+FFFD
/// (as [replaceNonInterchangeCharacters] does) rather than being refused,
/// whether the text wrote it plainly or as a `\u` escape. Two keys of one
/// object that are the same once replaced are refused as a key named twice.
/// Not exported: `JsonObject` and `JsonValue` name the choice.
Object? decodeCheckedJson(
  String text,
  Set<String> integerFieldsAsStrings, {
  required bool replacing,
}) {
  // Before jsonDecode: a web build's jsonDecode walks nested lists by
  // recursion and would run out of stack before any later check, and any
  // jsonDecode costs as much as the keys of each object times each other
  // when a sender has chosen keys whose hashes collide.
  refuseDeepNestingWideObjectsAndTooManyValues(text);
  final value = _decodeQuietly(text);
  final (:quote, :replaced) = _refuseDuplicateKeysAndUnsafeIntegers(
    text,
    integerFieldsAsStrings,
    replacing: replacing,
  );
  if (quote.isEmpty) return replaced ? _replacedThroughout(value) : value;
  final quoted = StringBuffer();
  var from = 0;
  for (final (:start, :end) in quote) {
    quoted
      ..write(text.substring(from, start))
      ..write('"')
      ..write(text.substring(start, end))
      ..write('"');
    from = end;
  }
  quoted.write(text.substring(from));
  final requoted = _decodeQuietly(quoted.toString());
  return replaced ? _replacedThroughout(requoted) : requoted;
}

/// [value], fresh from `jsonDecode`, with every key and string passed
/// through [replaceNonInterchangeCharacters]. The scan has already refused
/// two keys that would then be the same, and nesting past
/// [jsonObjectNestingLimit], so this recursion is bounded.
Object? _replacedThroughout(Object? value) => switch (value) {
      final String s => replaceNonInterchangeCharacters(s),
      final Map<String, Object?> m => <String, Object?>{
          for (final MapEntry(:key, :value) in m.entries)
            replaceNonInterchangeCharacters(key): _replacedThroughout(value),
        },
      final List<Object?> l => [for (final e in l) _replacedThroughout(e)],
      _ => value,
    };

/// [text] decoded by `jsonDecode`, or a [FormatException] that repeats none
/// of it. Every decode here goes through this, so none can pass the text on:
/// not as `source`, and not in a web build's message, which is the
/// browser's and quotes the text.
Object? _decodeQuietly(String text) {
  try {
    return jsonDecode(text);
  } on FormatException catch (e) {
    throw FormatException('not JSON text', null, e.offset);
  }
}

/// Throws a [FormatException] where [text] opens an object or list more than
/// [jsonObjectNestingLimit] deep, names a key past [keyCountLimit] in one
/// object, or has its value count pass [jsonValueCountLimit]. It reads the
/// text one character at a time without recursing or hashing, so any text,
/// JSON or not, is safe to give it; brackets inside a string are not
/// nesting.
///
/// Every decode here runs it first. For text that goes to `jsonDecode`
/// itself, run it before: `jsonDecode` builds a map of each object's keys,
/// and a sender can choose keys that make that map cost as much as the keys
/// times each other.
void refuseDeepNestingWideObjectsAndTooManyValues(
  String text, {
  int keyCountLimit = jsonObjectKeyCountLimit,
}) {
  // One entry per open object or list: the keys an object has named so far,
  // or null for a list.
  final open = <int?>[];
  var expectingKey = false;
  var values = 0;
  void countValueAt(int at) {
    if (++values > jsonValueCountLimit) {
      throw FormatException(
          'more than $jsonValueCountLimit values in all', null, at);
    }
  }

  var i = 0;
  while (i < text.length) {
    final c = text.codeUnitAt(i);
    switch (c) {
      case _quote:
        if (expectingKey && open.isNotEmpty && open.last != null) {
          final keys = open.last! + 1;
          if (keys > keyCountLimit) {
            throw FormatException(
              'an object of more than $keyCountLimit keys',
              null,
              i,
            );
          }
          open.last = keys;
        } else {
          countValueAt(i);
        }
        expectingKey = false;
        i++;
        while (i < text.length && text.codeUnitAt(i) != _quote) {
          i += text.codeUnitAt(i) == _backslash ? 2 : 1;
        }
        i++;
      case _openBrace || _openBracket:
        countValueAt(i);
        if (open.length == jsonObjectNestingLimit) {
          throw FormatException(
            'objects and lists nested more than $jsonObjectNestingLimit deep',
            null,
            i,
          );
        }
        open.add(c == _openBrace ? 0 : null);
        expectingKey = c == _openBrace;
        i++;
      case _closeBrace || _closeBracket:
        if (open.isNotEmpty) open.removeLast();
        expectingKey = false;
        i++;
      case _comma:
        expectingKey = open.isNotEmpty && open.last != null;
        i++;
      // Outside a string, a digit or minus sign can only start a number,
      // whose characters are passed over here so its digits count once.
      case _ when c == _minus || _isDigit(c):
        countValueAt(i);
        while (i < text.length &&
            switch (text.codeUnitAt(i)) {
              _dot || _e || _capitalE || _plus || _minus => true,
              final d => _isDigit(d),
            }) {
          i++;
        }
      // Outside a string, a letter that starts a value starts one of these
      // three; their other letters are passed over here, one at a time.
      case _t || _f || _n:
        countValueAt(i);
        i++;
      default:
        i++;
    }
  }
}

/// Throws a [FormatException] at the first string of [text] that is not
/// [isInterchangeText], the first integer past 2^53 - 1 in size that is not
/// the value of a field named in [asStrings], the first number [_number]
/// refuses for its double, or, once an object of [text] closes, the first
/// key it names a second time. [text] is JSON that `jsonDecode` has already
/// accepted, so this walks its structure without checking its syntax again.
///
/// When [replacing], a string that is not [isInterchangeText] is not
/// refused: a key is compared with the others once its characters are
/// replaced, and [replaced] says whether any string needs replacing.
///
/// Returns, as [quote], where in [text] each integer that is the value of
/// a field named in [asStrings] is written, in order, and as [replaced]
/// whether any string needs replacing.
({List<({int start, int end})> quote, bool replaced})
    _refuseDuplicateKeysAndUnsafeIntegers(
  String text,
  Set<String> asStrings, {
  required bool replacing,
}) {
  final quote = <({int start, int end})>[];
  var replaced = false;
  // One entry per open object or list: the keys an object has named so far,
  // or null for a list. Kept in a list and sorted when the object closes,
  // not in a map, since a map of keys whose hashes the sender chose to
  // collide costs as much as the keys times each other.
  final open = <List<({String compared, String written, int at})>?>[];
  var expectingKey = false;
  // The key just read, whose value comes next; null inside a list.
  String? valueOf;

  var i = 0;
  while (i < text.length) {
    switch (text.codeUnitAt(i)) {
      case _openBrace:
        open.add([]);
        expectingKey = true;
        valueOf = null;
        i++;
      case _openBracket:
        open.add(null);
        expectingKey = false;
        valueOf = null;
        i++;
      case _closeBrace || _closeBracket:
        if (open.removeLast() case final keys?) _refuseKeyNamedTwice(keys);
        expectingKey = false;
        i++;
      case _comma:
        expectingKey = open.last != null;
        valueOf = null;
        i++;
      case _quote:
        final (key: written, :end) = _string(text, i);
        var key = written;
        if (!isInterchangeText(written)) {
          if (!replacing) {
            throw FormatException(
              'a string with a lone surrogate or a noncharacter',
              null,
              i,
            );
          }
          key = replaceNonInterchangeCharacters(written);
          replaced = true;
        }
        if (expectingKey) {
          open.last!.add((compared: key, written: written, at: i));
          valueOf = key;
        } else {
          valueOf = null;
        }
        expectingKey = false;
        i = end;
      // Outside a string, a digit or minus sign can only start a number.
      case final c when c == _minus || _isDigit(c):
        final asString = valueOf != null && asStrings.contains(valueOf);
        final (:end, :isInteger) = _number(text, i, refuseUnsafe: !asString);
        if (asString && isInteger) quote.add((start: i, end: end));
        valueOf = null;
        i = end;
      default:
        i++;
    }
  }
  return (quote: quote, replaced: replaced);
}

/// Throws a [FormatException] at the first key of [keys], one object's keys
/// in the order written, that names an earlier one a second time. Each key
/// is as compared with the others (replaced, when replacing), as written,
/// and where in the text it starts.
void _refuseKeyNamedTwice(
    List<({String compared, String written, int at})> keys) {
  if (keys.length < 2) return;
  // By key, then by place, so a key named twice is next to its first naming.
  keys.sort((a, b) => switch (a.compared.compareTo(b.compared)) {
        0 => a.at.compareTo(b.at),
        final byKey => byKey,
      });
  ({String compared, String written, int at})? first;
  ({String compared, String written, int at})? second;
  for (var k = 1; k < keys.length; k++) {
    final (earlier, later) = (keys[k - 1], keys[k]);
    if (earlier.compared == later.compared &&
        (second == null || later.at < second.at)) {
      (first, second) = (earlier, later);
    }
  }
  if (second == null) return;
  throw FormatException(
    // The same once replaced but written differently: the clash is the
    // replacement's, not the sender's.
    first!.written == second.written
        ? 'a key named twice in one object'
        : 'a key named twice in one object once its lone '
            'surrogates and noncharacters are replaced',
    null,
    second.at,
  );
}

/// The index just past the number starting at [start] in [text], and whether
/// it is written as an integer; refusing a number too large for a double, a
/// fraction whose double is whole, and, when [refuseUnsafe], an integer past
/// 2^53 - 1 in size.
({int end, bool isInteger}) _number(
  String text,
  int start, {
  required bool refuseUnsafe,
}) {
  final digitsStart = text.codeUnitAt(start) == _minus ? start + 1 : start;
  var i = digitsStart;
  while (i < text.length && _isDigit(text.codeUnitAt(i))) {
    i++;
  }
  final digits = text.substring(digitsStart, i);
  // A fraction or exponent makes it a double, and its own digits must not be
  // read as a second number, so the whole of it is passed over here.
  var isInteger = true;
  while (i < text.length &&
      switch (text.codeUnitAt(i)) {
        _dot || _e || _capitalE || _plus || _minus => true,
        final c => _isDigit(c),
      }) {
    isInteger = false;
    i++;
  }
  // jsonDecode reads a literal too large for a double (`1e400`) as infinity,
  // which no JSON value is and jsonEncode refuses, so it is refused here,
  // where its offset is known. An integer that large is refused below, or
  // read as its digits.
  if (!isInteger) {
    // jsonDecode has accepted this text, so it parses; were it not to, it is
    // refused rather than read as some number that would pass both checks.
    final value = double.tryParse(text.substring(start, i)) ??
        (throw FormatException('a number that is not a double', null, start));
    if (!value.isFinite) {
      throw FormatException('a number too large for a double', null, start);
    }
    // A fraction too fine for a double (`2.0000000000000001`), or too small
    // (`1e-400`), becomes a whole double, which every integer reader would
    // take; only here is the text still there to show it was a fraction.
    if (value == value.truncateToDouble() &&
        !_writtenWhole(text.substring(digitsStart, i))) {
      throw FormatException(
        'a fraction that a double reads as a whole number',
        null,
        start,
      );
    }
    // A whole number past 2^53 written as a double (`9007199254740993.0`)
    // was rounded with no word, and below 1e21 jsonEncode cannot write it
    // as RFC 8785 does, so it is refused here, where its offset is known.
    if (canonicalNumber(value) == null) {
      throw FormatException(
        'a whole number from 2^53 to 1e21 in size',
        null,
        start,
      );
    }
  }
  // JSON writes no leading zeros in an integer, so a longer run of digits is
  // a bigger number, and runs of the same length compare as strings do.
  if (refuseUnsafe &&
      isInteger &&
      (digits.length > _maxSafeInteger.length ||
          digits.length == _maxSafeInteger.length &&
              digits.compareTo(_maxSafeInteger) > 0)) {
    throw FormatException(
      'integer past 2^53 - 1 in size, which a web build reads inexactly',
      null,
      start,
    );
  }
  return (end: i, isInteger: isInteger);
}

bool _isDigit(int c) => c >= _zero && c <= _nine;

/// Whether [number], a JSON number without its sign (`1.5e1`, `0.25`), is a
/// whole number as written, read from its digits alone so no rounding can
/// decide it: it is when no digit but a zero comes after the point once the
/// exponent has moved it.
///
/// Each character is looked at a fixed number of times, since the text is
/// the sender's and may be a number of any length.
bool _writtenWhole(String number) {
  var e = 0;
  while (e < number.length &&
      number.codeUnitAt(e) != _e &&
      number.codeUnitAt(e) != _capitalE) {
    e++;
  }
  final exponentText = e == number.length ? '0' : number.substring(e + 1);
  // An exponent too long for an int moves the point past every digit, to
  // the right or, when negative, to the left.
  final exponent = int.tryParse(exponentText) ??
      (exponentText.startsWith('-') ? -(1 << 31) : 1 << 31);
  final point = number.indexOf('.');
  final wholeDigits = point < 0 || point > e ? e : point;
  // The last digit that is not a zero; the point is passed over.
  var last = e - 1;
  while (last >= 0 &&
      (number.codeUnitAt(last) == _zero || number.codeUnitAt(last) == _dot)) {
    last--;
  }
  // Only zeros: zero, which is whole wherever the point is.
  if (last < 0) return true;
  // The digits up to and including that one, not counting the point.
  final significant = point >= 0 && point < last ? last : last + 1;
  return significant <= wholeDigits + exponent;
}

/// 2^53 - 1, the largest integer that every double between it and zero
/// stands for exactly, so a web build reads it as written.
const _maxSafeInteger = '9007199254740991';

/// The string whose opening quote is at [start] in [text], unescaped, and the
/// index just past its closing quote.
({String key, int end}) _string(String text, int start) {
  var i = start + 1;
  StringBuffer? unescaped;
  var runStart = i;
  while (true) {
    final c = text.codeUnitAt(i);
    if (c == _quote) {
      final run = text.substring(runStart, i);
      final key = unescaped == null ? run : (unescaped..write(run)).toString();
      return (key: key, end: i + 1);
    }
    if (c != _backslash) {
      i++;
      continue;
    }
    unescaped ??= StringBuffer();
    unescaped.write(text.substring(runStart, i));
    final escaped = text.codeUnitAt(i + 1);
    if (escaped == _u) {
      // One UTF-16 code unit, so a surrogate pair written as two escapes
      // comes out as the same string as the character written plainly.
      unescaped.writeCharCode(
        int.parse(text.substring(i + 2, i + 6), radix: 16),
      );
      i += 6;
    } else {
      unescaped.writeCharCode(switch (escaped) {
        _b => 0x08,
        _f => 0x0C,
        _n => 0x0A,
        _r => 0x0D,
        _t => 0x09,
        // `\"`, `\\` and `\/` stand for the character after the backslash.
        _ => escaped,
      });
      i += 2;
    }
    runStart = i;
  }
}

const _openBrace = 0x7B;
const _closeBrace = 0x7D;
const _openBracket = 0x5B;
const _closeBracket = 0x5D;
const _comma = 0x2C;
const _plus = 0x2B;
const _minus = 0x2D;
const _dot = 0x2E;
const _zero = 0x30;
const _nine = 0x39;
const _e = 0x65;
const _capitalE = 0x45;
const _quote = 0x22;
const _backslash = 0x5C;
const _b = 0x62;
const _f = 0x66;
const _n = 0x6E;
const _r = 0x72;
const _t = 0x74;
const _u = 0x75;
