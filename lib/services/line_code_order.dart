final _lineNumber = RegExp(r'^\d+');

({int group, int number, String code}) _orderKey(String value) {
  final code = value.trim().toUpperCase();
  final number = int.tryParse(_lineNumber.stringMatch(code) ?? '');
  final group = switch (code) {
    'A' => 0,
    'B' => 1,
    _ => number == null ? 3 : 2,
  };
  return (group: group, number: number ?? 0, code: code);
}

int compareLineCodes(String a, String b) {
  final left = _orderKey(a);
  final right = _orderKey(b);
  final groupOrder = left.group.compareTo(right.group);
  if (groupOrder != 0) return groupOrder;
  final numberOrder = left.number.compareTo(right.number);
  if (numberOrder != 0) return numberOrder;
  return left.code.compareTo(right.code);
}
