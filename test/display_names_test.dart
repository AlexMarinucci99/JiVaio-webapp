import 'package:flutter_test/flutter_test.dart';
import 'package:master_lines/services/display_names.dart';

void main() {
  test('line names drop the repeated code and soften capitals', () {
    expect(
      displayLineName(
        'LINEA 11A TERMINALBUS COLLEMAGGIO ROIO MONTELUCO',
        '11A',
      ),
      'Terminalbus Collemaggio Roio Monteluco',
    );
    expect(
      displayLineName(
        'LINEA 2 TERMINALBUS COLLEMAGGIO VIA XX SETTEMBRE AQUILONE',
        '2',
      ),
      'Terminalbus Collemaggio Via XX Settembre Aquilone',
    );
    expect(
      displayLineName("PIAZZA D'ARMI DI L'AQUILA", '7'),
      "Piazza D'Armi di L'Aquila",
    );
    expect(displayLineName('Terminal-L\'aquilone', '1'), "Terminal-L'aquilone");
    expect(displayLineName('LINEA 5', '5'), 'Linea 5');
    expect(displayLineName('A', 'A'), 'A');
  });

  test('stop names keep codes, abbreviations and mixed case words', () {
    expect(
      displayStopName('VIA CALDORA fronte Collemaggio'),
      'Via Caldora fronte Collemaggio',
    );
    expect(
      displayStopName('BV. MARTINI fronte SS615 Via Ponte'),
      'BV. Martini fronte SS615 Via Ponte',
    );
    expect(displayStopName('MONTELUCO INGEGNERIA'), 'Monteluco Ingegneria');
    expect(displayStopName('SR615  Pianola lato PL'), 'SR615 Pianola lato PL');
    expect(
      displayStopName('VIALE CRISPI fro XXIV Maggio'),
      'Viale Crispi fro XXIV Maggio',
    );
  });
}
