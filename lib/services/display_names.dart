/// Display helpers for names that arrive in capitals from GTFS and AMA
/// timetables ("LINEA 11A TERMINALBUS COLLEMAGGIO ROIO MONTELUCO").
/// They change only what is shown: search and matching keep the raw names.
library;

const _lowercaseWords = {
  'a',
  'ad',
  'al',
  'alla',
  'alle',
  'allo',
  'agli',
  'ai',
  'da',
  'dal',
  'dalla',
  'dalle',
  'dai',
  'dagli',
  'di',
  'del',
  'della',
  'delle',
  'dello',
  'dei',
  'degli',
  'e',
  'ed',
  'in',
  'nel',
  'nella',
  'per',
  'su',
  'sul',
  'sulla',
  'con',
  'fronte',
  'lato',
  'fra',
  'tra',
};

final _roman = RegExp(r'^[IVXLCDM]+$');
final _letters = RegExp(r'[A-Za-zÀ-ÖØ-öø-ÿ]');
final _upper = RegExp(r'[A-ZÀ-ÖØ-Þ]');

bool _isMostlyUpper(String value) {
  final letters = _letters.allMatches(value).length;
  if (letters == 0) return false;
  return _upper.allMatches(value).length / letters >= .7;
}

String _capitalize(String word) {
  if (word.isEmpty) return word;
  return word[0].toUpperCase() + word.substring(1).toLowerCase();
}

/// Turns one capitalised word into "Word", keeping codes (SR615, SS17),
/// roman numerals (XX, XXIV) and short abbreviations (BV., PL) as they are.
String _wordCase(String word, {required bool first}) {
  if (!_isMostlyUpper(word)) return word;
  final core = word.replaceAll(RegExp(r'[^A-Za-zÀ-ÖØ-öø-ÿ]'), '');
  if (core.isEmpty) return word;
  if (RegExp(r'\d').hasMatch(word)) return word;
  final lowered = word.toLowerCase();
  if (!first && _lowercaseWords.contains(lowered)) return lowered;
  if (core.length > 1 && _roman.hasMatch(core)) return word;
  if (core.length <= 2) {
    final lower = word.toLowerCase();
    if (!first && _lowercaseWords.contains(lower)) return lower;
    return word;
  }
  if (word.endsWith('.') && core.length <= 3) return word;
  final lower = word.toLowerCase();
  if (!first && _lowercaseWords.contains(lower)) return lower;
  // L'AQUILA → L'Aquila, SANT'ELIA → Sant'Elia, TERMINAL-AQUILONE → Terminal-Aquilone
  return word.splitMapJoin(
    RegExp(r"[A-Za-zÀ-ÖØ-öø-ÿ]+"),
    onMatch: (m) => _capitalize(m[0]!),
    onNonMatch: (s) => s,
  );
}

String _caseWords(String value) {
  final words = value.split(' ');
  var first = true;
  return [
    for (final word in words)
      if (word.isEmpty)
        word
      else
        (() {
          final result = _wordCase(word, first: first);
          first = false;
          return result;
        })(),
  ].join(' ');
}

/// Name of a line as shown to people. Drops a leading "LINEA <code>" that
/// repeats the badge and softens names written all in capitals.
String displayLineName(String name, String code) {
  var value = name.replaceAll(RegExp(r'\s+'), ' ').trim();
  final trimmedCode = code.trim();
  if (trimmedCode.isNotEmpty) {
    final prefix = RegExp(
      '^linea\\s+${RegExp.escape(trimmedCode)}\\b[\\s:·-]*',
      caseSensitive: false,
    );
    final stripped = value.replaceFirst(prefix, '').trim();
    if (stripped.isNotEmpty) value = stripped;
  }
  if (_isMostlyUpper(value)) value = _caseWords(value);
  return value;
}

/// Stop name as shown in timetables: words written in capitals become
/// "Word", the rest of the name is left as it was typed.
String displayStopName(String name) =>
    _caseWords(name.replaceAll(RegExp(r'\s+'), ' ').trim());
