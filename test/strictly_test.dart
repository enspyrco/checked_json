import 'package:checked_json/checked_json.dart';
import 'package:test/test.dart';

enum Case {
  edited,
  deleted;

  static Case? parse(String s) =>
      Case.values.where((c) => c.name == s).firstOrNull;
}

sealed class Change {}

final class Edited extends Change {
  Edited(this.text, this.quote);
  final String text;
  final Quote? quote;
}

final class Deleted extends Change {}

final class Quote {
  Quote(this.text);
  final String text;

  static Quote fromJson(JsonObject json) =>
      json.strictly((r) => Quote(r.string('text')));
}

Change decodeChange(JsonObject json) => json.strictly(
    (r) => switch (r.parsed('case', Case.parse, WantedPhrase('a case'))) {
          Case.edited =>
            Edited(r.string('text'), r.decodedOrNull('quote', Quote.fromJson)),
          Case.deleted => Deleted(),
        });

/// A [JsonFieldException] whose field is [field].
Matcher refusing(String field) => throwsA(
    isA<JsonFieldException>().having((e) => '${e.path}', 'path', field));

void main() {
  group('strictly', () {
    test('builds from the fields it reads', () {
      final c = decodeChange(JsonObject.of({
        'case': 'edited',
        'text': 'hi',
        'quote': {'text': 'q'},
      }));
      expect(c, isA<Edited>().having((e) => e.quote?.text, 'quote', 'q'));
      expect(decodeChange(JsonObject.of({'case': 'deleted'})), isA<Deleted>());
    });

    test('takes an optional field that is absent', () {
      final c = decodeChange(JsonObject.of({'case': 'edited', 'text': 'hi'}));
      expect(c, isA<Edited>().having((e) => e.quote, 'quote', isNull));
    });

    test('refuses a field it never read, without repeating its key', () {
      expect(
        () => decodeChange(JsonObject.of({'case': 'deleted', 'text': 'hi'})),
        throwsA(isA<JsonFieldException>()
            .having((e) => '${e.path}', 'path', '')
            .having(
                (e) => e.message,
                'message',
                'the value is not limited to the fields its decoder reads '
                    '(1 more)')),
      );
    });

    test('refuses an unknown case', () {
      expect(
        () => decodeChange(JsonObject.of({'case': 'moved'})),
        refusing('case'),
      );
    });

    test('names the nested object that holds a field it never read', () {
      expect(
        () => decodeChange(JsonObject.of({
          'case': 'edited',
          'text': 'hi',
          'quote': {'text': 'q', 'extra': 1},
        })),
        refusing('quote'),
      );
    });

    test('counts has() as a read even when the field is absent', () {
      final json = JsonObject.of({'a': 1});
      expect(json.strictly((r) => (r.integer('a'), r.has('b'))), (1, false));
    });

    test('refuses a field read only in another case', () {
      int? read(JsonObject json) =>
          json.strictly((r) => r.boolean('x') ? r.integer('y') : null);
      expect(read(JsonObject.of({'x': true, 'y': 2})), 2);
      expect(() => read(JsonObject.of({'x': false, 'y': 2})), refusing(''));
    });

    test('a reader kept past its strictly refuses to read', () {
      late RecordingJsonReader kept;
      JsonObject.of({'a': 1}).strictly((r) {
        kept = r;
        return r.integer('a');
      });
      expect(() => kept.integer('a'), throwsStateError);
      expect(() => kept.has('a'), throwsStateError);
      expect(() => kept.decodedFields((v) => v), throwsStateError);
    });

    test('a reader kept past its strictly refuses to read an empty object', () {
      late RecordingJsonReader kept;
      JsonObject.empty.strictly((r) => kept = r);
      expect(() => kept.decodedFields((v) => v), throwsStateError);
    });

    test('a reader is closed when its builder throws', () {
      late RecordingJsonReader kept;
      expect(
        () => JsonObject.of({'a': 1}).strictly<int>((r) {
          kept = r;
          throw const FormatException('no');
        }),
        throwsFormatException,
      );
      expect(() => kept.integer('a'), throwsStateError);
    });

    test('object, objectOrNull and objects give plain JsonObjects', () {
      final json = JsonObject.of({
        'o': {'x': 1},
        'os': [
          {'x': 1},
        ],
      });
      final (o, maybe, os) = json.strictly(
          (r) => (r.object('o'), r.objectOrNull('o'), r.objects('os')));
      expect(o, isNot(isA<RecordingJsonReader>()));
      expect(o.runtimeType, JsonObject);
      expect(maybe.runtimeType, JsonObject);
      expect(os.single.runtimeType, JsonObject);
      // Its fields are not recorded: reading none of them refuses nothing.
      expect(o.keys, ['x']);
    });
  });

  group('the readers strictly shares with JsonObject', () {
    final json = JsonObject.of({
      'case': 'edited',
      'n': 3,
      'quotes': [
        {'text': 'a'},
        {'text': 'b', 'extra': true},
      ],
    });

    test('parsed reads a string through parse', () {
      expect(
          json.parsed('case', Case.parse, WantedPhrase('a case')), Case.edited);
      expect(() => json.parsed('n', Case.parse, WantedPhrase('a case')),
          refusing('n'));
      expect(json.parsedOrNull('absent', Case.parse, WantedPhrase('a case')),
          isNull);
    });

    test('oneOf names every value it could have been', () {
      expect(json.oneOf('case', Case.values, (c) => c.name), Case.edited);
      expect(
        () => json.oneOf('n', Case.values, (c) => c.name),
        throwsA(isA<JsonFieldException>()
            .having((e) => e.wanted, 'wanted', 'one of `edited`, `deleted`')),
      );
    });

    test('oneOf names every value of one it can walk only once', () {
      Iterable<Case> once() sync* {
        yield* Case.values;
      }

      final values = once().iterator;
      final single = Iterable.generate(
          Case.values.length, (_) => (values..moveNext()).current);
      expect(
        () => json.oneOf('n', single, (c) => c.name),
        throwsA(isA<JsonFieldException>()
            .having((e) => e.wanted, 'wanted', 'one of `edited`, `deleted`')),
      );
    });

    test('decodedList names the element a refusal is in', () {
      expect(() => json.decodedList('quotes', Quote.fromJson),
          refusing('quotes[1]'));
      expect(
        () => JsonObject.of({
          'quotes': [
            {'text': 1},
          ],
        }).decodedList('quotes', Quote.fromJson),
        refusing('quotes[0].text'),
      );
      expect(
        JsonObject.of({
          'quotes': [
            {'text': 'a'},
          ],
        }).decodedList('quotes', Quote.fromJson).single.text,
        'a',
      );
    });
  });
}
