import 'package:checked_json/checked_json.dart';
import 'package:test/test.dart';

Matcher refusedAt(String path) =>
    throwsA(isA<JsonFieldException>().having((e) => '${e.path}', 'path', path));

/// `under` puts a name the code knows in front of a value's path, for a
/// record held inside something the code names that is no key on the wire.
void main() {
  final raw = <String, Object?>{
    'decision': {
      'read': {'path': 7},
    },
  };

  test('a refusal from a read of it starts with the name', () {
    final decided = JsonObject.parse(raw)!.under('decided');
    expect(
      () => decided.object('decision').object('read').string('path'),
      refusedAt('decided.decision.read.path'),
    );
  });

  test('a value read from it carries the name in its path', () {
    final input = JsonValue.parse(raw).under('input');
    expect('${input.path}', 'input');
    expect('${input.asObject().value('decision').path}', 'input.decision');
  });

  test('on an object, it stays an object', () {
    final JsonObject o = JsonObject.parse(raw)!.under('serving');
    expect(o.decodedFields((v) => v).single.where.toString(), 'serving{0}');
  });

  test('on a value a read reached, the name goes in front of its route', () {
    final read = JsonObject.parse(raw)!.object('decision');
    expect('${read.under('decided').path}', 'decided.decision');
  });

  test('a name is written as any path name is, quoted when it must be', () {
    final o = JsonObject.parse(raw)!.under('a.b');
    expect(() => o.string('x'), refusedAt('"a.b".x'));
  });

  test('every kind of value takes it', () {
    for (final v in [
      JsonValue.parse('s'),
      JsonValue.parse(1),
      JsonValue.parse(true),
      JsonValue.parse(null),
      JsonValue.parse([1]),
      JsonValue.parse(<String, Object?>{}),
    ]) {
      expect('${v.under('n').path}', 'n', reason: '$v');
      expect(v.under('n'), v, reason: 'the value itself is unchanged');
    }
  });
}
