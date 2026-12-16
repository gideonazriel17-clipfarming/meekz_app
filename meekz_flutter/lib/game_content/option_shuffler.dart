import 'dart:math';

/// Returns [options] in a random order. The input is not changed.
///
/// Pass a seeded [Random] in tests so the order is repeatable.
List<String> shuffleOptions(List<String> options, Random random) {
  return List<String>.of(options)..shuffle(random);
}

/// Returns [options] in a random order that differs from [avoidOrder] (the
/// order the child saw the first time), so a repeated item cannot be
/// answered by remembering the button position.
///
/// A single option is returned unchanged. Throws [ArgumentError] if
/// [avoidOrder] is not a permutation of [options].
List<String> reshuffleOptions(
  List<String> options, {
  required List<String> avoidOrder,
  required Random random,
}) {
  if (avoidOrder.length != options.length ||
      !avoidOrder.toSet().containsAll(options) ||
      options.toSet().length != options.length) {
    throw ArgumentError.value(
      avoidOrder,
      'avoidOrder',
      'must be a permutation of the (unique) options',
    );
  }
  if (options.length < 2) {
    return List<String>.of(options);
  }

  final result = shuffleOptions(options, random);
  if (_sameOrder(result, avoidOrder)) {
    // Rotating a list of unique items by one always changes the order.
    result.add(result.removeAt(0));
  }
  return result;
}

bool _sameOrder(List<String> a, List<String> b) {
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}
