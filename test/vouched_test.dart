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
        final least = spec.fieldOrNull('minimum')?.asVouchedInteger();
        final most = spec.fieldOrNull('maximum')?.asVouchedInteger();
        if ((least != null && n < least.value) ||
            (most != null && n > most.value)) {
          throw JsonFieldException.at(
              v.path, WantedPhrase.integerFrom(least, most));
        }
      } else {
        final length = v.asString().runes.length;
        final least = spec.fieldOrNull('minLength')?.asVouchedInteger();
        final most = spec.fieldOrNull('maxLength')?.asVouchedInteger();
        if ((least != null && length < least.value) ||
            (most != null && length > most.value)) {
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
    VouchedNumber n(int v) =>
        VouchedJsonValue.notWrittenBySender(JsonValue.decode('$v'))
            .asVouchedInteger();

    test('give each bound that is there', () {
      expect(WantedPhrase.integerFrom(n(1), n(10)).text,
          'an integer from 1 to 10');
      expect(WantedPhrase.integerFrom(n(1), null).text,
          'an integer of at least 1');
      expect(WantedPhrase.integerFrom(null, n(10)).text,
          'an integer of at most 10');
      expect(
          WantedPhrase.integerFrom(n(3), n(3)).text, 'an integer equal to 3');
      expect(WantedPhrase.integerFrom(null, null).text, 'an integer');
      expect(
          WantedPhrase.numberFrom(
                  VouchedJsonValue.notWrittenBySender(JsonValue.decode('0.5'))
                      .asVouchedNumber(),
                  const VouchedNumber.constant(2))
              .text,
          'a number from 0.5 to 2');
      expect(WantedPhrase.stringOfCodePoints(n(1), n(200)).text,
          'a string of 1 to 200 code points');
      expect(WantedPhrase.stringOfCodePoints(n(1), null).text,
          'a string of at least 1 code point');
      expect(WantedPhrase.stringOfCodePoints(null, n(5)).text,
          'a string of at most 5 code points');
      expect(WantedPhrase.stringOfCodePoints(n(3), n(3)).text,
          'a string of exactly 3 code points');
      expect(WantedPhrase.stringOfCodePoints(null, null).text, 'a string');
      expect(
          WantedPhrase.listOfItems(n(1), n(5)).text, 'a list of 1 to 5 items');
      expect(WantedPhrase.listOfItems(n(2), null).text,
          'a list of at least 2 items');
      expect(WantedPhrase.listOfItems(null, n(1)).text,
          'a list of at most 1 item');
      expect(WantedPhrase.listOfItems(null, null).text, 'a list');
    });

    test('write each listed value quoted, on one line', () {
      final odd = VouchedJsonValue.notWrittenBySender(
              JsonValue.decode('"two\\nlines \\"q\\""'))
          .asVouchedText();
      expect(WantedPhrase.oneOf([const VouchedText.constant('a'), odd]).text,
          'one of "a", "two\\u000alines \\"q\\""');
      expect('$odd', '"two\\u000alines \\"q\\""');
      expect(odd.text, 'two\nlines "q"');
    });

    test('say so when a schema lists no values', () {
      expect(WantedPhrase.oneOf(const []).text, 'one of no listed values');
    });
  });

  test('a vouched name is written as a path writes any name', () {
    final call = JsonObject.decode('{"a.b": 1}');
    expect('${call.path.vouched(const VouchedText.constant('a.b'))}', '"a.b"');
    expect('${call.vouchedValue(const VouchedText.constant('a.b')).path}',
        '"a.b"');
  });

  // Text that came through decode, of or parse becomes vouched only through
  // the one constructor that says the sender wrote none of it. Matched by
  // name, not call, so a tear-off or a line break before `(` counts too.
  test('nothing but vouched_json.dart makes vouched text or numbers', () {
    final makers = <String>[];
    final made = RegExp(r'VouchedText\._|VouchedNumber\._|'
        r'VouchedJsonValue\.notWrittenBySender|'
        r'Vouched(Text|Number)\.constant');
    for (final file in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      for (final (i, line) in file.readAsLinesSync().indexed) {
        if (made.hasMatch(line)) {
          makers.add('${file.uri.pathSegments.last}:${i + 1}');
        }
      }
    }
    expect(makers, everyElement(startsWith('vouched_json.dart:')));
    expect(makers, isNotEmpty);
  }, testOn: 'vm');
}
