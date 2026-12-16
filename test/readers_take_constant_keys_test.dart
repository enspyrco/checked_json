import 'dart:io';

import 'package:test/test.dart';

/// A reader's key goes into the path a refusal prints, so every public
/// reader takes it as a constant. This reads the readers' source, so a
/// reader added without the annotation fails here, not in a dependent's log.
void main() {
  test('every public reader marks its key @mustBeConst', () {
    // `has` and `raw` put their key in no path: neither refuses.
    // valueAtKeyFromData's path names its field by position instead.
    const noPath = {'has', 'raw', 'valueAtKeyFromData'};
    final unmarked = <String>[];
    String? member;
    for (final line
        in File('lib/src/json_field_readers.dart').readAsLinesSync()) {
      final declared = RegExp(r'^  \S.*?\b(\w+)(<[^>]*>)?\(').firstMatch(line);
      if (declared != null) member = declared.group(1);
      if (member == null || member.startsWith('_') || noPath.contains(member)) {
        continue;
      }
      if (RegExp(r'\bString k\b').hasMatch(line) &&
          !line.contains('@mustBeConst String k')) {
        unmarked.add('$member: ${line.trim()}');
      }
    }
    expect(unmarked, isEmpty);
  }, testOn: 'vm');

  // The phrase a refusal prints is a WantedPhrase, whose constructor takes
  // only a constant; a public parameter taking a plain String would let a
  // phrase built from the data through.
  test('no public member takes its wanted phrase as a String', () {
    final plain = <String>[];
    for (final file in Directory('lib/src').listSync().whereType<File>()) {
      String? member;
      for (final line in file.readAsLinesSync()) {
        final declared =
            RegExp(r'^  \S.*?\b([\w.]+)(<[^>]*>)?\(').firstMatch(line);
        if (declared != null) member = declared.group(1);
        if (member == null || member.split('.').last.startsWith('_')) continue;
        if (line.contains('String wanted')) {
          plain.add('$member: ${line.trim()}');
        }
      }
    }
    expect(plain, isEmpty);
  }, testOn: 'vm');
}
