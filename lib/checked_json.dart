/// A JSON object you only get by checking a value, which nothing can change:
/// [JsonObject], its typed readers, and the [JsonFieldException] they throw
/// naming the field by its whole [FieldPath]; [JsonValue] for a value of any
/// kind; [MutableJsonObject] for building one; and
/// [decodeJsonRefusingDuplicateKeysAndUnsafeIntegers] for wire text of any
/// JSON kind. [isInterchangeText] is the rule every door holds a string
/// to, and [replaceNonInterchangeCharacters] makes any text pass it.
/// [VouchedJsonValue] and [VouchedText] let a refusal name what a schema the
/// sender did not write declares.
library;

export 'src/decode_json.dart' hide decodeCheckedJson;
export 'src/interchange_text.dart'
    show isInterchangeText, replaceNonInterchangeCharacters;
export 'src/json_object.dart';
