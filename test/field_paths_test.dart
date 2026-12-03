import 'package:checked_json/checked_json.dart';
import 'package:test/test.dart';

/// A [JsonFieldException] whose field is [field].
Matcher at(String field) =>
    throwsA(isA<JsonFieldException>().having((e) => e.field, 'field', field));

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
            .having((e) => e.field, 'field', '')
            .having((e) => e.message, 'message', startsWith('the object '))),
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

  test('a path the calling code wrote is kept, inside the one it is in', () {
    expect(
      () => JsonObject.decode('{"q": {}}').decoded(
          'q', (o) => throw JsonFieldException('inputs.x', 'a string')),
      at('q.inputs.x'),
    );
    expect(
      () => JsonObject.decode('{"qs": [{}]}')
          .decodedList('qs', (o) => throw JsonFieldException('', 'a verdict')),
      at('qs[0]'),
    );
  });

  test('decode refuses a number too large for a double', () {
    expect(
      () => JsonObject.decode('{"n": 1e400}'),
      throwsA(isA<FormatException>()
          .having(
              (e) => e.message, 'message', 'a number too large for a double')
          .having((e) => e.source, 'source', isNull)),
    );
    expect(() => JsonObject.decode('{"n": [[-1e400]]}'), throwsFormatException);
    expect(JsonObject.decode('{"n": 1e300}').number('n'), 1e300);
  });
}
