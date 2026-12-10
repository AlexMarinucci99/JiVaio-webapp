String stopNameKey(String value) {
  const accented = 'ÀÁÂÄÈÉÊËÌÍÎÏÒÓÔÖÙÚÛÜÇÑàáâäèéêëìíîïòóôöùúûüçñ';
  const plain = 'aaaaeeeeiiiioooouuuucnaaaaeeeeiiiioooouuuucn';
  final normalized = value.replaceAllMapped(
    RegExp('[$accented]'),
    (match) => plain[accented.indexOf(match[0]!)],
  );
  return normalized
      .toLowerCase()
      .replaceAll(RegExp(r"[.'’]"), '')
      .replaceAll(RegExp(r'[ \t\r\n\v\f]+'), ' ')
      .trim();
}

typedef RegistryStop = ({String id, String name});

RegistryStop? similarStop(String key, Map<String, RegistryStop> registry) {
  int distance(String other) {
    var previous = List.generate(other.length + 1, (i) => i);
    for (var i = 1; i <= key.length; i++) {
      final current = [i];
      for (var j = 1; j <= other.length; j++) {
        final options = [
          previous[j] + 1,
          current[j - 1] + 1,
          previous[j - 1] + (key[i - 1] == other[j - 1] ? 0 : 1),
        ]..sort();
        current.add(options.first);
      }
      previous = current;
    }
    return previous.last;
  }

  RegistryStop? match;
  var best = 4;
  for (final entry in registry.entries) {
    if ((entry.key.length - key.length).abs() >= best) continue;
    final score = distance(entry.key);
    if (score < best) {
      best = score;
      match = entry.value;
    }
  }
  return match;
}
