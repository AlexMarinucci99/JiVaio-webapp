import 'package:flutter_test/flutter_test.dart';
import 'package:master_lines/ui/report_issue.dart';

void main() {
  test('la segnalazione prepara una bozza per JiVaio senza inviarla', () {
    final target = reportEmail('Segnala un problema o un bug', lineCode: '14D');
    expect(target.scheme, 'mailto');
    expect(target.path, 'maestrocomandantesupremo@gmail.com');
    expect(target.queryParameters, {
      'subject': 'JiVaio · Segnala un problema o un bug · 14D',
    });
    expect(target.toString(), isNot(contains('+')));
    expect(reportEmail('Errore & ritardo').queryParameters, {
      'subject': 'JiVaio · Errore & ritardo',
    });
  });
}
