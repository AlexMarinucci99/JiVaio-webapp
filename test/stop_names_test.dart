import 'package:flutter_test/flutter_test.dart';
import 'package:master_lines/services/stop_names.dart';

void main() {
  test('normalizza grafia, accenti e punteggiatura come PostgreSQL', () {
    for (final name in ['Piazza Duomo', 'piazza  duomo', 'Piazza Duomo ']) {
      expect(stopNameKey(name), 'piazza duomo');
    }
    expect(stopNameKey('Università'), stopNameKey("Universita'"));
    expect(stopNameKey('S.S. 80'), 'ss 80');
    expect(stopNameKey(' ÀÒÛ\tÉñ ’.'), 'aou en');
  });

  test('suggerisce la fermata più vicina solo entro tre modifiche', () {
    const duomo = (id: 'duomo', name: 'Piazza Duomo');
    const registry = {'piazza duomo': duomo};
    expect(similarStop('piaza duomo', registry), duomo);
    expect(similarStop('stazione', registry), isNull);
  });
}
