part of 'json_object.dart';

/// Text the sender did not write, which a refusal may therefore repeat: a
/// field name or a listed value from the schema a value is checked against.
/// The sender is whoever wrote the value a refusal is about (a model's tool
/// call, a request body, a platform's event); a refusal goes back to them
/// and into logs, so it never repeats their text.
///
/// It is made in two ways only. In code, from a constant
/// (`VouchedText('count')`), as a reader's key is. At run time, only from a
/// [VouchedJsonValue], whose one constructor is where a caller says, by
/// name, that the sender wrote none of a whole document.
final class VouchedText {
  const VouchedText(@mustBeConst this.text);
  const VouchedText._(this.text);

  final String text;

  @override
  bool operator ==(Object other) => other is VouchedText && other.text == text;

  @override
  int get hashCode => Object.hash(VouchedText, text);

  @override
  String toString() => text;
}

/// A JSON value the sender did not write, such as a tool's input schema
/// that a model's call is checked against, whose keys and strings a refusal
/// may repeat as [VouchedText].
///
/// checked_json cannot tell who wrote a value, so this is a claim the caller
/// makes once per document, at the place that knows its author: the module
/// that wrote the schema in code, or the reader that verified the logbook
/// entry holding it. It holds for every key and string inside, including
/// any copied in from elsewhere. Never wrap a value the sender wrote or
/// could have shaped, such as the call itself, a request body, or an object
/// built with `JsonObject.of` from either: every key and string in it could
/// then reach a refusal, and from there a log.
///
/// The value itself is [value], read with the usual readers; the members
/// here only hand out what is inside it still vouched for.
final class VouchedJsonValue {
  /// [value], of which the sender wrote no part.
  const VouchedJsonValue.notWrittenBySender(this.value);

  final JsonValue value;

  /// This string, as text a refusal may repeat.
  VouchedText asVouchedText() => VouchedText._(value.asString());

  /// The field [k] of this object, still vouched for; refused when absent.
  VouchedJsonValue field(@mustBeConst String k) =>
      VouchedJsonValue.notWrittenBySender(value.asObject()._present(k));

  /// The field [k] of this object, still vouched for; null when absent or
  /// null.
  VouchedJsonValue? fieldOrNull(@mustBeConst String k) {
    final o = value.asObject();
    return o._lookup(k) == null
        ? null
        : VouchedJsonValue.notWrittenBySender(o._present(k));
  }

  /// Every field of this object, each key as [VouchedText] beside its value,
  /// still vouched for, in the order the object holds them.
  List<({VouchedText key, VouchedJsonValue value})> fields() {
    final o = value.asObject();
    return List.unmodifiable([
      for (final k in o.keys)
        (
          key: VouchedText._(k),
          value: VouchedJsonValue.notWrittenBySender(o._field(k)),
        ),
    ]);
  }

  /// Every element of this list, still vouched for.
  List<VouchedJsonValue> elements() => List.unmodifiable([
        for (final e in value.asList()) VouchedJsonValue.notWrittenBySender(e),
      ]);
}
