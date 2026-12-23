import 'package:checked_json/checked_json.dart';
import 'package:test/test.dart';

/// The field a refusal from [read] names.
String refusedAt(void Function() read) {
  try {
    read();
  } on JsonFieldException catch (e) {
    return '${e.path}';
  }
  fail('read was not refused');
}

void main() {
  final json = JsonObject.decode(
      '{"meta": {"name": 7, "inner": {"deep": true}}, "items": [{"id": 1}, {"id": "x"}]}');

  group('a refusal names the whole path walked to reach it', () {
    test('through an object read and returned before the refusal', () {
      expect(refusedAt(() => json.object('meta').string('name')), 'meta.name');
    });

    test('through several', () {
      expect(
          refusedAt(() => json.object('meta').object('inner').string('deep')),
          'meta.inner.deep');
    });

    test('through a list of objects', () {
      expect(refusedAt(() => json.objects('items')[1].integer('id')),
          'items[1].id');
    });

    test('through decoded inside a chained read, without naming a step twice',
        () {
      expect(
          refusedAt(() =>
              json.object('meta').decoded('inner', (o) => o.string('deep'))),
          'meta.inner.deep');
    });

    test('through decodedList', () {
      expect(refusedAt(() => json.decodedList('items', (o) => o.integer('id'))),
          'items[1].id');
    });

    test('through strictly on a chained read', () {
      expect(
          refusedAt(() => json
              .object('meta')
              .strictly((r) => r.object('inner').string('deep'))),
          'meta.inner.deep');
      expect(
          refusedAt(() => json.object('meta').strictly((r) => r.raw('name'))),
          'meta');
    });

    test('and a refusal the caller builds from the value it was handed', () {
      expect(
          refusedAt(() => json.object('meta').decoded(
              'inner',
              (o) => throw JsonFieldException.at(
                  o.path.named('why'), WantedPhrase('a reason')))),
          'meta.inner.why');
    });
  });

  group('the route belongs to the read, not to the object', () {
    test('two routes to equal fields each name their own', () {
      final shared = JsonObject.of({'x': 'not a number'});
      final doc = JsonObject.of({
        'author': shared,
        'list': [shared],
      });
      expect(refusedAt(() => doc.object('author').integer('x')), 'author.x');
      expect(refusedAt(() => doc.objects('list')[0].integer('x')), 'list[0].x');
      expect(refusedAt(() => doc.object('author').integer('x')), 'author.x');
    });

    test('storing a read object drops its route', () {
      final meta = json.object('meta');
      for (final built in [
        JsonObject.of({'m': meta}),
        JsonObject.empty.withFields({'m': meta}),
        (MutableJsonObject()..['m'] = meta).toJsonObject(),
        JsonObject.of({
          'l': [meta]
        }),
      ]) {
        // cast-ok: test fixture built above, a list when 'm' is absent
        final m = built['m'] ?? (built['l']! as List<Object?>).single;
        // cast-ok: test fixture built above, an object
        final o = m! as JsonObject;
        expect(refusedAt(() => o.string('name')), 'name');
      }
    });

    test('strings and objects refuse the element that is wrong, by place', () {
      final doc = JsonObject.decode('{"tags": ["a", 1], "qs": [{}, "x"]}');
      expect(refusedAt(() => doc.strings('tags')), 'tags[1]');
      expect(refusedAt(() => doc.objects('qs')), 'qs[1]');
      expect(refusedAt(() => doc.strings('qs')), 'qs[0]');
    });

    test('an object built from a read one starts a new read', () {
      final meta = json.object('meta');
      for (final built in [
        meta.withFields({'x': 1}),
        meta.without({'inner'}),
        JsonObject.merge([meta]),
        meta.toMutable().toJsonObject(),
      ]) {
        expect(refusedAt(() => built.string('name')), 'name');
      }
      expect(
          refusedAt(() => meta.withFields({
                'createdAt': {'at': DateTime.utc(2026)},
              })),
          'createdAt.at');
    });

    test('a position counts the fields of the object it is read from', () {
      final table = JsonObject.decode('{"t": {"a": 1, "b": "x"}}').object('t');
      expect(
          refusedAt(() => table.decodedFields((v) => v.asInteger())), 't{1}');
      expect(
          refusedAt(
              () => table.without({'a'}).decodedFields((v) => v.asInteger())),
          '{0}');
    });

    test('parse hands back a read object with its route', () {
      expect(
          refusedAt(
              () => JsonObject.parse(json.valueOrNull('meta'))!.string('name')),
          'meta.name');
      expect(
          refusedAt(() => JsonObject.parse(json.raw('meta'))!.string('name')),
          'name');
    });

    test('equality ignores the route', () {
      expect(json.object('meta'), json['meta']);
      expect(json.object('meta').hashCode, json['meta'].hashCode);
    });
  });

  group('JSON held in a string is read on that string\'s route', () {
    final outer = JsonObject.decode(
        '{"req": {"body": "{\\"user\\": {\\"id\\": \\"x\\"}, \\"n\\": [1, true]}"}}');

    test('a refusal inside names the whole way there', () {
      final body = outer.object('req').value('body').asDecodedJson();
      expect(refusedAt(() => body.asObject().object('user').integer('id')),
          'req.body.user.id');
      expect(refusedAt(() => body.asObject().string('n')), 'req.body.n');
      expect(
          refusedAt(() => body.asObject().value('n').asList().last.asInteger()),
          'req.body.n[1]');
    });

    test('what it decodes equals what JsonValue.decode makes', () {
      expect(outer.object('req').value('body').asDecodedJson(),
          JsonValue.decode('{"user": {"id": "x"}, "n": [1, true]}'));
    });

    test('a value that is not a string is refused at its own path', () {
      expect(refusedAt(() => outer.value('req').asDecodedJson()), 'req');
    });

    test('text decode refuses is refused at the string, saying why', () {
      for (final (text, why) in [
        ('{"a": 1, "a": 2}', 'a key named twice in one object'),
        ('{"a": ', 'not JSON text'),
        ('[1e400]', 'a number too large for a double'),
      ]) {
        final v = JsonObject.of({'s': text}).value('s');
        expect(
          v.asDecodedJson,
          throwsA(isA<JsonFieldException>()
              .having((e) => '${e.path}', 'path', 's')
              .having((e) => e.wanted, 'wanted', contains(why))),
          reason: text,
        );
      }
    });
  });
}
