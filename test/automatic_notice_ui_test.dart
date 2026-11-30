@TestOn('browser')
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:master_lines/i18n/app_language.dart';
import 'package:master_lines/i18n/notice_translator.dart';
import 'package:master_lines/models/transit_models.dart';
import 'package:master_lines/ui/public_pages.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('public notice shows machine translation and its original', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final translator = NoticeTranslator(
      client: MockClient((request) async {
        final q = request.url.queryParameters['q']!;
        final values = {
          'Avviso': 'Meldung',
          'Fermata chiusa': 'Haltestelle geschlossen',
          'Dalle 8:00': 'Ab 8:00',
        };
        return http.Response(
          jsonEncode({
            'responseStatus': 200,
            'responseData': {'translatedText': values[q]},
          }),
          200,
        );
      }),
    );
    final language = AppLanguage.forTesting(
      automatic: true,
      translator: translator,
    )..code = 'de';
    final alert = ServiceAlert.fromJson({
      'title': 'Avviso',
      'summary': 'Fermata chiusa',
      'details': 'Dalle 8:00',
      'isPublished': true,
    });
    await tester.pumpWidget(
      LanguageScope(
        language: language,
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: AlertCard(alert: alert)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Meldung'), findsOneWidget);
    expect(find.text('Haltestelle geschlossen'), findsOneWidget);
    expect(find.text('Ab 8:00'), findsOneWidget);
    expect(
      find.text('Traduzione automatica: verifica il testo originale.'),
      findsWidgets,
    );
    await tester.tap(find.text('Mostra testo originale').last);
    await tester.pumpAndSettle();
    expect(find.text('Fermata chiusa'), findsOneWidget);
    expect(find.text('Dalle 8:00'), findsOneWidget);
  });
}
