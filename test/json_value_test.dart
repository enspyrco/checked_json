import 'dart:convert';

import 'package:checked_json/checked_json.dart';
import 'package:test/test.dart';

/// A [JsonFieldException] whose field is [field] and whose message is
/// [message], when one is given.
Matcher refusedAt(String field, [String? message]) => throwsA(
      isA<JsonFieldException>()
          .having((e) => '${e.path}', 'path', field)
          .having((e) => e.message, 'message', message ?? anything),
    );

/// What kind of value [v] is, by a switch the compiler checks is whole.
String kindOf(JsonValue v) => switch (v) {
      JsonObject() => 'object',
      JsonList() => 'list',
      JsonString() => 'string',
      JsonNumber() => 'number',
      JsonBoolean() => 'boolean',
      JsonNull() => 'null',
    };

void main() {
  group('JsonValue.decode', () {
    test('reads every kind of value', () {
      expect(
        [
          for (final text in ['{}', '[]', '"s"', '1.5', 'true', 'null'])
            kindOf(JsonValue.decode(text)),
        ],
        ['object', 'list', 'string', 'number', 'boolean', 'null'],
      );
    });

    test('refuses what JsonObject.decode refuses, at any kind', () {
      for (final text in [
        '[{"a": 1, "a": 2}]',
        '[99999999999999999999]',
        '1e400',
        '${'[' * 600}${']' * 600}',
        'not json',
      ]) {
        expect(() => JsonValue.decode(text), throwsFormatException,
            reason: text);
      }
    });

    test('reads integerFieldsAsStrings as JsonObject.decode does', () {
      expect(
        JsonValue.decode('[{"id": 12345678901234567890}]',
                integerFieldsAsStrings: {'id'})
            .asList()
            .single
            .asObject()
            .string('id'),
        '12345678901234567890',
      );
    });
  });

  group('JsonValue.parse', () {
    test('a JsonValue is itself, and null is JsonNull', () {
      final v = JsonValue.decode('[1]');
      expect(JsonValue.parse(v), same(v));
      expect(JsonValue.parse(null), isA<JsonNull>());
    });

    test('copies a map, naming a field inside by position', () {
      expect(
        () => JsonValue.parse({
          'x': 1,
          'key': {'k': DateTime(2026)},
        }),
        refusedAt('{1}{0}'),
      );
    });

    test('refuses a value that is not JSON, rather than returning null', () {
      expect(
        () => JsonValue.parse(DateTime(2026)),
        refusedAt('', 'the value is not a JSON value'),
      );
      expect(() => JsonValue.parse(double.nan), refusedAt(''));
    });
  });

  group('the as readers', () {
    final json = JsonObject.decode(
        '{"s": "x", "n": 2.0, "b": true, "z": null, "o": {"k": 1}, '
        '"l": [1, {"id": "x"}]}');

    test('read the kind they name', () {
      expect(json.value('s').asString(), 'x');
      expect(json.value('n').asInteger(), 2);
      expect(json.value('n').asNumber(), 2.0);
      expect(json.value('b').asBoolean(), isTrue);
      expect(json.value('z'), isA<JsonNull>());
      expect(json.value('o').asObject().integer('k'), 1);
      expect(json.value('l').asList().length, 2);
    });

    // A web build reads every whole number as an int, so these reach the int
    // case there and the double case on the VM; both must refuse them.
    test('asInteger reads up to 2^53 - 1', () {
      expect(
          JsonValue.decode('9007199254740991.0').asInteger(), 9007199254740991);
      expect(JsonValue.decode('-9007199254740991e0').asInteger(),
          -9007199254740991);
    });

    // A whole number from 2^53 to 1e21 has no one form: a double there
    // stands for its neighbours too, and RFC 8785 writes no `.0`.
    test('decode refuses a whole number from 2^53 to 1e21, by its offset', () {
      for (final text in [
        '9007199254740993e0',
        '9007199254740992.0',
        '-9007199254740992.0',
        '1e20',
      ]) {
        expect(
            () => JsonValue.decode(text),
            throwsA(isA<FormatException>()
                .having((e) => e.offset, 'offset', 0)
                .having((e) => e.message, 'message',
                    'a whole number from 2^53 to 1e21 in size')),
            reason: text);
        expect(() => JsonObject.decode('{"n": $text}'),
            throwsA(isA<FormatException>()),
            reason: text);
      }
    });

    // 2^60, an int our own code built. On the VM it is exact; on the web it
    // is a double that also stands for its neighbours. Either way it has no
    // RFC 8785 form, so it is not a JSON value here.
    const twoTo60 = 1152921504606846976;

    test('parse refuses an int from 2^53 built in code, on VM and web alike',
        () {
      expect(
          () => JsonValue.parse(twoTo60), throwsA(isA<JsonFieldException>()));
      expect(
          () => JsonObject.of({'n': -twoTo60}),
          refusedAt('n',
              '`n` is not a fraction, or a whole number under 2^53 or from 1e21 in size'));
    });

    test('wholeNumber still reads an int past 2^53 on the VM', () {
      expect(wholeNumber(-twoTo60), -twoTo60);
    }, testOn: 'vm');

    test('wholeNumber refuses an int past 2^53 on the web', () {
      expect(wholeNumber(-twoTo60), isNull);
    }, testOn: 'browser');

    test('refuse anything else, naming where the value was reached', () {
      expect(() => json.value('s').asInteger(),
          refusedAt('s', '`s` is not an integer'));
      expect(() => json.value('o').asList(), refusedAt('o'));
      expect(() => json.value('l').asList()[1].asObject().integer('id'),
          refusedAt('l[1].id'));
      expect(() => JsonValue.decode('"x"').asBoolean(),
          refusedAt('', 'the value is not true or false'));
    });

    test('asParsed refuses null, a throw, and a value that is no string', () {
      expect(json.value('n').asNumber(), 2);
      expect(
          () => json
              .value('s')
              .asParsed<int>((_) => null, WantedPhrase('a count')),
          refusedAt('s', '`s` is not a count'));
      expect(() => json.value('s').asParsed(int.parse, WantedPhrase('a count')),
          refusedAt('s'));
      expect(() => json.value('n').asParsed(int.parse, WantedPhrase('a count')),
          refusedAt('n'));
      expect(
          json.value('s').asParsed((s) => s.length, WantedPhrase('a word')), 1);
    });

    // The Future fails later with int.parse's FormatException, which holds
    // the string; left unhandled, it would fail this test from outside.
    test('asParsed refuses a parse that returns a Future', () {
      const secret = 'PLANTED-sk-9f2c';
      expect(
        () => JsonValue.decode('"$secret"').asParsed<Future<int>>(
            (s) async => int.parse(s), WantedPhrase('a count')),
        throwsA(isA<ArgumentError>()
            .having((e) => '$e', 'text', isNot(contains(secret)))),
      );
    });

    test('value refuses an absent field and valueOrNull reads it as null', () {
      expect(
          () => json.value('gone'), refusedAt('gone', '`gone` is not present'));
      expect(json.valueOrNull('gone'), isNull);
      expect(json.valueOrNull('z'), isNull);
      expect(json.valueOrNull('s')?.asString(), 'x');
    });
  });

  group('a list', () {
    test('is no Dart List, and hands out each element with its place', () {
      final l = JsonValue.decode('{"xs": ["a", 1]}').asObject().value('xs');
      expect(l, isNot(isA<List<Object?>>()));
      expect(
          [for (final e in l.asList()) e.path.toString()], ['xs[0]', 'xs[1]']);
      expect(() => l.asList().map((e) => e.asString()).toList(),
          refusedAt('xs[1]'));
    });
  });

  group('jsonEncode and equality', () {
    test('every kind writes back as the text it came from', () {
      const text = '{"a":[1,2.5,"s",true,null,{"b":{}}]}';
      expect(jsonEncode(JsonValue.decode(text)), text);
      expect(jsonEncode(JsonValue.decode(text).asObject().value('a')),
          '[1,2.5,"s",true,null,{"b":{}}]');
      expect(jsonEncode(JsonValue.decode('"s"')), '"s"');
    });

    test('equality is by value and ignores where it was reached', () {
      final json =
          JsonObject.decode('{"a": [1, {"b": "s"}], "c": [1, {"b": "s"}]}');
      expect(json.value('a'), json.value('c'));
      expect(json.value('a').hashCode, json.value('c').hashCode);
      expect(json.value('a').asList()[0], JsonValue.decode('1.0'));
      expect(JsonValue.decode('"s"'), isNot(JsonValue.decode('"t"')));
    });

    test('a value a read handed out is stored as its plain value', () {
      final json = JsonObject.decode('{"l": [1], "s": "x", "o": {"k": "v"}}');
      final built = JsonObject.of({
        'l': json.value('l'),
        's': json.value('s'),
        'o': json.value('o'),
      });
      expect(built, json);
      expect(built.list('l'), [1]);
      expect(() => built.object('o').integer('k'), refusedAt('o.k'));
    });
  });

  group('FieldPath', () {
    test('is built only from a value, and extends it', () {
      final o = JsonObject.decode('{"a": {"b": [{}]}}')
          .object('a')
          .objects('b')
          .single;
      expect(o.path.toString(), 'a.b[0]');
      expect(o.path.named('c').position(2).element(1).toString(),
          'a.b[0].c{2}[1]');
      expect(JsonObject.decode('{}').path.isEmpty, isTrue);
    });

    test('a refusal carries the path it names, equal by its steps', () {
      final json = JsonObject.decode('{"a": {"b": 1}}');
      try {
        json.object('a').string('b');
      } on JsonFieldException catch (e) {
        expect(e.path, json.object('a').path.named('b'));
        expect(e.path.hashCode, json.object('a').path.named('b').hashCode);
        expect(e.path, isNot(json.object('a').path.position(0)));
        expect(e.message, '`${e.path}` is not a string');
        return;
      }
      fail('not refused');
    });
  });

  group('decodedFields', () {
    final json = JsonObject.decode(
        '{"t": {"alice": {"n": 1}, "bob": {"n": 2}, "carol": {"n": "x"}}}');

    test('hands back each key, what read made of its value, and where', () {
      final fields =
          JsonObject.decode('{"t": {"alice": {"n": 1}, "bob": {"n": 2}}}')
              .object('t')
              .decodedFields((v) => v.asObject().integer('n'));
      expect([
        for (final f in fields) (f.key, f.value, '${f.where}')
      ], [
        ('alice', 1, 't{0}'),
        ('bob', 2, 't{1}'),
      ]);
    });

    test('a refusal from read names the position, never the key', () {
      expect(
        () => json.object('t').decodedFields((v) => v.asObject().integer('n')),
        refusedAt('t{2}.n', '`t{2}.n` is not an integer'),
      );
    });

    test('the caller refuses a key by where', () {
      expect(
        () {
          for (final (:where, :key, value: _)
              in json.object('t').decodedFields((v) => v)) {
            if (key.startsWith('b')) {
              throw JsonFieldException.at(
                  where, WantedPhrase('a name not starting b'));
            }
          }
        },
        refusedAt('t{1}'),
      );
    });

    test('inside strictly, every field counts as read', () {
      expect(
        JsonObject.decode('{"x": 1, "y": 2}')
            .strictly((r) => r.decodedFields((v) => v.asInteger()))
            .length,
        2,
      );
    });
  });
}
