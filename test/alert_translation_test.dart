import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:master_lines/i18n/app_language.dart';
import 'package:master_lines/models/transit_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(rootBundle.clear);

  testWidgets('field translations remain distinct and reject stale sources', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final language = await AppLanguage.load();
    await language.select('de');
    final alert = ServiceAlert.fromJson({
      'title': 'Avviso',
      'summary': 'Avviso',
      'details': 'Dettagli aggiornati',
      'translations': {
        'de': {'Avviso': 'Alte Übersetzung', 'Dettagli aggiornati': 'Falsch'},
      },
      'fieldTranslations': {
        'de': {
          'title': {'source': 'Avviso', 'text': 'Titel'},
          'summary': {'source': 'Avviso', 'text': 'Zusammenfassung'},
          'details': {'source': 'Dettagli precedenti', 'text': 'Alte Details'},
        },
      },
    });
    final restored = ServiceAlert.fromJson(alert.toJson());
    expect(language.alertField(restored, 'title', restored.title), 'Titel');
    expect(
      language.alertField(restored, 'summary', restored.summary),
      'Zusammenfassung',
    );
    expect(
      language.alertField(restored, 'details', restored.details),
      'Dettagli aggiornati',
    );
    expect(restored.fieldTranslations['de']!['details']!.text, 'Alte Details');
  });

  testWidgets('legacy translations and the included catalog still work', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final language = await AppLanguage.load();
    await language.select('de');
    final alert = ServiceAlert.fromJson({
      'title': 'Titolo personalizzato',
      'summary': 'Sciopero generale del 20 novembre 2026',
      'translations': {
        'de': {'Titolo personalizzato': 'Eigener Titel'},
      },
      'fieldTranslations': {
        'de': {
          'details': {'source': 7, 'text': 'invalid'},
        },
      },
    });
    expect(language.alertField(alert, 'title', alert.title), 'Eigener Titel');
    expect(
      language.alertField(alert, 'summary', alert.summary),
      'Generalstreik am 20. November 2026',
    );
    expect(
      ServiceAlert.fromJson(alert.toJson())
          .translations['de']!['Titolo personalizzato'],
      'Eigener Titel',
    );
  });
}
