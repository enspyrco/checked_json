import 'dart:io';

import 'package:checked_json/checked_json.dart';
import 'package:test/test.dart';

/// A refusal may name what the schema a value is checked against declares,
/// when the caller says the sender wrote none of that schema; the sender's
/// own text still never reaches a refusal.
void main() {
  const secret = 'PLANTED-sk-9f2c';

  Matcher refused(String message) => throwsA(
      isA<JsonFieldException>().having((e) => e.message, 'message', message));

  // A schema the way agent_loop meets one: inside an entry that came
  // through decode with everything else, vouched for where it is read.
  final entry = JsonObject.decode('''
    {"makeup": {"tool": {"input": {
      "properties": {
        "count": {"type": "integer", "minimum": 1, "maximum": 10},
        "mode": {"enum": ["fast", "full"]},
        "query": {"type": "string", "minLength": 1, "maxLength": 200}
      },
      "required": ["count", "query"]
    }}}}''');
  final schema = VouchedJsonValue.notWrittenBySender(
      entry.object('makeup').object('tool').value('input'));

  /// [call] checked against [schema], refusing as tool_definition would.
  void check(JsonObject call) {
    for (final name in schema.field('required').elements()) {
      call.vouchedValue(name.asVouchedText());
    }
    for (final (:key, value: spec) in schema.field('properties').fields()) {
      final v = call.vouchedValueOrNull(key);
      if (v == null) continue;
      final s = spec.value.asObject();
      if (spec.fieldOrNull('enum') case final listed?) {
        final values = [for (final e in listed.elements()) e.asVouchedText()];
        if (!values.map((t) => t.text).contains(v.asString())) {
          throw JsonFieldException.at(v.path, WantedPhrase.oneOf(values));
        }
      } else if (s.string('type') == 'integer') {
        final n = v.asInteger();
        final (least, most) =
            (s.integerOrNull('minimum'), s.integerOrNull('maximum'));
        if ((least != null && n < least) || (most != null && n > most)) {
          throw JsonFieldException.at(
              v.path, WantedPhrase.integerFrom(least, most));
        }
      } else {
        final length = v.asString().runes.length;
        final (least, most) =
            (s.integerOrNull('minLength'), s.integerOrNull('maxLength'));
        if ((least != null && length < least) ||
            (most != null && length > most)) {
          throw JsonFieldException.at(
              v.path, WantedPhrase.stringOfCodePoints(least, most));
        }
      }
    }
  }

  group('a call checked against a vouched schema is refused by name', () {
    test('an absent required field, at its name', () {
      expect(() => check(JsonObject.decode('{"count": 3}')),
          refused('`query` is not present'));
    });

    test('an integer out of bounds, with the bounds', () {
      expect(() => check(JsonObject.decode('{"count": 30, "query": "q"}')),
          refused('`count` is not an integer from 1 to 10'));
    });

    test('a value not listed, with the listed values', () {
      expect(
          () => check(JsonObject.decode(
              '{"count": 3, "query": "q", "mode": "$secret"}')),
          refused('`mode` is not one of "fast", "full"'));
    });

    test('a string too long, in code points', () {
      expect(
          () =>
              check(JsonObject.decode('{"count": 3, "query": "${'x' * 201}"}')),
          refused('`query` is not a string of 1 to 200 code points'));
    });

    test('a field of the wrong kind, by the usual reader, at its name', () {
      expect(
          () => check(JsonObject.decode('{"count": "$secret", "query": "q"}')),
          refused('`count` is not an integer'));
    });

    test('a call that keeps to the schema passes', () {
      check(JsonObject.decode('{"count": 3, "query": "q", "mode": "full"}'));
    });
  });

  group('the phrases', () {
    test('give each bound that is there', () {
      expect(WantedPhrase.integerFrom(1, 10).text, 'an integer from 1 to 10');
      expect(
          WantedPhrase.integerFrom(1, null).text, 'an integer of at least 1');
      expect(
          WantedPhrase.integerFrom(null, 10).text, 'an integer of at most 10');
      expect(WantedPhrase.integerFrom(null, null).text, 'an integer');
      expect(WantedPhrase.numberFrom(0.5, 2).text, 'a number from 0.5 to 2');
      expect(WantedPhrase.stringOfCodePoints(1, 200).text,
          'a string of 1 to 200 code points');
      expect(WantedPhrase.stringOfCodePoints(null, 5).text,
          'a string of at most 5 code points');
      expect(WantedPhrase.stringOfCodePoints(null, null).text, 'a string');
      expect(WantedPhrase.listOfItems(1, 5).text, 'a list of 1 to 5 items');
      expect(
          WantedPhrase.listOfItems(2, null).text, 'a list of at least 2 items');
      expect(WantedPhrase.listOfItems(null, 100).text,
          'a list of at most 100 items');
      expect(WantedPhrase.listOfItems(null, null).text, 'a list');
    });

    test('write each listed value quoted, on one line', () {
      final odd = VouchedJsonValue.notWrittenBySender(
              JsonValue.decode('"two\\nlines \\"q\\""'))
          .asVouchedText();
      expect(WantedPhrase.oneOf([const VouchedText('a'), odd]).text,
          'one of "a", "two\\u000alines \\"q\\""');
    });
  });

  test('a vouched name is written as a path writes any name', () {
    final call = JsonObject.decode('{"a.b": 1}');
    expect('${call.path.vouched(const VouchedText('a.b'))}', '"a.b"');
    expect('${call.vouchedValue(const VouchedText('a.b')).path}', '"a.b"');
  });

  // Text that came through decode, of or parse becomes VouchedText only
  // through the one constructor that says the sender wrote none of it.
  test('nothing but notWrittenBySender makes vouched text from data', () {
    final makers = <String>[];
    for (final file in Directory('lib/src').listSync().whereType<File>()) {
      final lines = file.readAsLinesSync();
      for (final (i, line) in lines.indexed) {
        if (line.contains('VouchedText._(') ||
            line.contains('VouchedJsonValue.notWrittenBySender(')) {
          makers.add('${file.uri.pathSegments.last}:${i + 1}');
        }
      }
    }
    expect(makers, everyElement(startsWith('vouched_json.dart:')));
    expect(makers, isNotEmpty);
  }, testOn: 'vm');
}
