@TestOn('browser')
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_lines/i18n/app_language.dart';
import 'package:master_lines/models/transit_models.dart';
import 'package:master_lines/ui/admin_page.dart';

void main() {
  final language = AppLanguage.forTesting();
  testWidgets(
    'editing a source retains the old translation but does not publish it as current',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final alert = ServiceAlert.fromJson({
        'title': 'Vecchio titolo',
        'summary': 'Riepilogo',
        'details': 'Dettagli',
        'translations': {
          'de': {'Vecchio titolo': 'Alter Titel'},
        },
      });
      ServiceAlert? saved;
      await tester.pumpWidget(
        LanguageScope(
          language: language,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => AlertEditor(
                      alert: alert,
                      onSave: (value) async {
                        saved = value;
                      },
                    ),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('alert-source-title')),
        'Nuovo titolo',
      );
      await tester.tap(find.text('Traduzioni').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Deutsch'));
      await tester.tap(find.text('Deutsch'));
      await tester.pumpAndSettle();
      final translation = find.byKey(
        const ValueKey('alert-translation-de-title'),
      );
      await tester.ensureVisible(translation);
      expect(
        tester.widget<TextFormField>(translation).controller!.text,
        'Alter Titel',
      );
      expect(
        find.text(
          'Il testo originale è cambiato: verifica e modifica la traduzione prima di pubblicarla.',
        ),
        findsWidgets,
      );
      await tester.tap(find.text('Salva avviso').last);
      await tester.pumpAndSettle();
      expect(saved, isNotNull);
      expect(saved!.fieldTranslations['de']!['title']!.text, 'Alter Titel');
      expect(saved!.translationFor('de', 'title', saved!.title), isNull);
      expect(
        saved!.translationFor('de', 'title', 'Vecchio titolo'),
        'Alter Titel',
      );
    },
  );
}
