import 'package:checked_json/checked_json.dart';
import 'package:test/test.dart';

/// A [JsonFieldException] whose field is [field].
Matcher at(String field) => throwsA(
    isA<JsonFieldException>().having((e) => '${e.path}', 'path', field));

void main() {
  group('a field with an empty name is never the object itself', () {
    test('when MutableJsonObject is given a value that is not JSON', () {
      expect(() => MutableJsonObject()[''] = DateTime(2026), at('""'));
      expect(
        () => MutableJsonObject()[''] = {'a': DateTime(2026)},
        at('"".a'),
      );
    });

    test('when a reader is asked for it', () {
      expect(() => JsonObject.of({'': 1}).string(''), at('""'));
    });

    test('when it is inside a decoded object', () {
      expect(
        () => JsonObject.decode('{"q": {"": 1}}')
            .decoded('q', (o) => o.string('')),
        at('q.""'),
      );
    });

    test('while an empty field still means the object itself', () {
      expect(
        () => JsonObject.decode('{"x": 1}').strictly((r) => r.has('a')),
        throwsA(isA<JsonFieldException>()
            .having((e) => '${e.path}', 'path', '')
            .having((e) => e.message, 'message', startsWith('the value '))),
      );
    });
  });

  test('a name holding a path character is written quoted', () {
    expect(() => JsonObject.of({'a.b': DateTime(2026)}), at('"a.b"'));
    expect(() => JsonObject.of({'{x}': DateTime(2026)}), at('"{x}"'));
    expect(
      () => JsonObject.of({
        'q': {'[0]': 1},
      }).decoded('q', (o) => o.string('[0]')),
      at('q."[0]"'),
    );
  });

  test('a path the calling code builds from a value names the whole path', () {
    expect(
      () => JsonObject.decode('{"q": {}}').decoded(
          'q',
          (o) => throw JsonFieldException.at(
              o.path.named('inputs').position(3), WantedPhrase('a string'))),
      at('q.inputs{3}'),
    );
    expect(
      () => JsonObject.decode('{"qs": [{}]}').decodedList(
          'qs',
          (o) =>
              throw JsonFieldException.at(o.path, WantedPhrase('a verdict'))),
      at('qs[0]'),
    );
  });

  test('decode refuses a number too large for a double, where it is', () {
    expect(
      () => JsonObject.decode('{"n": 1e400}'),
      throwsA(isA<FormatException>()
          .having(
              (e) => e.message, 'message', 'a number too large for a double')
          .having((e) => e.offset, 'offset', 6)
          .having((e) => e.source, 'source', isNull)),
    );
    expect(() => JsonObject.decode('{"n": [[-1e400]]}'), throwsFormatException);
    expect(JsonObject.decode('{"n": 1e300}').number('n'), 1e300);
  });

  test('every door refuses a number too large for a double', () {
    for (final decode in <void Function(String)>[
      decodeJsonRefusingDuplicateKeysAndUnsafeIntegers,
      JsonValue.decode,
    ]) {
      expect(
        () => decode('[1, 1e400]'),
        throwsA(isA<FormatException>()
            .having((e) => e.offset, 'offset', 4)
            .having((e) => e.source, 'source', isNull)),
      );
      expect(() => decode('-1E+999'), throwsFormatException);
    }
    expect(
        decodeJsonRefusingDuplicateKeysAndUnsafeIntegers('[1e308]'), [1e308]);
  });

  test('a fraction a double rounds to a whole number is refused, where it is',
      () {
    for (final text in [
      '2.0000000000000001',
      '9007199254740990.6',
      '1e-400',
      '-1e-400',
      '123456789012345678.5',
      '0.5e-400',
    ]) {
      expect(
        () => JsonValue.decode('[1, $text]'),
        throwsA(isA<FormatException>()
            .having((e) => e.message, 'message',
                'a fraction that a double reads as a whole number')
            .having((e) => e.offset, 'offset', 4)
            .having((e) => e.source, 'source', isNull)),
        reason: text,
      );
    }
    expect(
        () => decodeJsonRefusingDuplicateKeysAndUnsafeIntegers(
            '[2.0000000000000001]'),
        throwsFormatException);
    expect(() => JsonObject.decode('{"n": 2.0000000000000001}'),
        throwsFormatException);
  });

  // Checking a long fraction digit by digit must take time in proportion to
  // its length; a search that restarts at every zero took 47 s on this text.
  // The decode runs synchronously, so a test timeout could not stop it: the
  // time is measured instead.
  test('a fraction of 80,000 digits is judged quickly', () {
    final zeros = '0' * 80000;
    final clock = Stopwatch()..start();
    expect(() => JsonValue.decode('[1.${zeros}1]'), throwsFormatException);
    expect(JsonValue.decode('[1.$zeros]').asList().single.asNumber(), 1.0);
    expect(clock.elapsed, lessThan(const Duration(seconds: 5)));
  });

  test('a number written whole, or a fraction a double keeps, is read', () {
    for (final (text, value) in [
      ('3.0', 3.0),
      ('1e2', 100.0),
      ('1.5e1', 15.0),
      ('100.000', 100.0),
      ('-0.0', -0.0),
      ('0.0e-5', 0.0),
      ('0.50000000000000000000', 0.5),
      ('0.10000000000000001', 0.1),
      ('0.1000000000000000055511151231257827', 0.1),
      ('3.14159265358979323846', 3.141592653589793),
      ('1.1000000000000001', 1.1),
      ('1e-300', 1e-300),
      ('5e-324', 5e-324),
    ]) {
      expect(JsonValue.decode(text).asNumber(), value, reason: text);
    }
  });
}
