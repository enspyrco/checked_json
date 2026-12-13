/// The one form a number is kept in, so `jsonEncode` writes it as RFC 8785
/// (JSON Canonicalization) does. Not exported: the decoder and the object
/// doors both use it, so the rule lives once.
library;

/// [n] as RFC 8785 writes it through `jsonEncode`, or null for a whole
/// number neither can write the same way.
///
/// A fraction, and a whole number from 1e21 up, `jsonEncode` already writes
/// as RFC 8785 does (`0.1`, `1e-7`, `1e+21`). A whole double below that gets
/// a `.0` RFC 8785 leaves off, so one under 2^53 in size is kept as the int
/// it equals (`1.0` is `1`, and `-0.0` is `0`). From 2^53 to 1e21 a whole
/// number is null: 2^53 is also what `9007199254740993.0` reads as, so no
/// whole number there is pinned down by a double, and an int there is one a
/// web build, where an int is a double, cannot hold either.
num? canonicalNumber(num n) {
  // Only a double holds a fraction. A web build's whole number is a double,
  // passes the test and fails the comparison, as the VM's int would.
  // number-test-ok: decides by value too; same answer on both platforms.
  if (n is double && n != n.truncateToDouble()) return n;
  // Whole here, so under 2^53 toInt is exact for a double and the same value
  // for an int. Compared, not measured with abs, which overflows on the VM's
  // smallest int.
  if (n > -twoTo53 && n < twoTo53) return n.toInt();
  if (n > -exponentFrom && n < exponentFrom) return null;
  return n;
}

/// 2^53, the first size at which a double no longer pins down one whole
/// number. JavaScript's `Number.MAX_SAFE_INTEGER` is one less, for the same
/// reason.
const twoTo53 = 9007199254740992.0;

/// The size from which a number is written with an exponent (`1e+21`), by
/// `jsonEncode` and by RFC 8785 alike.
const exponentFrom = 1e21;

/// What a `JsonFieldException` refusing a number [canonicalNumber] gives
/// null for says it should have been.
const canonicalNumberWanted =
    'a fraction, or a whole number under 2^53 or from 1e21 in size';
