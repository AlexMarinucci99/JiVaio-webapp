import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:master_lines/i18n/notice_translator.dart';
import 'package:master_lines/i18n/app_language.dart';
import 'package:master_lines/models/transit_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'translates segments, preserves lines, decodes entities and caches',
    () async {
      var requests = 0;
      final client = MockClient((request) async {
        requests++;
        expect(request.url.host, 'api.mymemory.translated.net');
        expect(request.url.queryParameters['langpair'], 'it|de');
        expect(
          utf8.encode(request.url.queryParameters['q']!).length,
          lessThanOrEqualTo(500),
        );
        return http.Response(
          jsonEncode({
            'responseStatus': 200,
            'responseData': {'translatedText': 'Bis 18:00 &amp; mehr'},
          }),
          200,
        );
      });
      final translator = NoticeTranslator(client: client);
      const source = 'Fino alle 18:00\n\nFino alle 18:00';
      expect(
        await translator.translate('de', source),
        'Bis 18:00 & mehr\n\nBis 18:00 & mehr',
      );
      expect(
        await translator.translate('de', source),
        'Bis 18:00 & mehr\n\nBis 18:00 & mehr',
      );
      expect(requests, 2);
      final restored = NoticeTranslator(client: client);
      expect(
        await restored.translate('de', source),
        'Bis 18:00 & mehr\n\nBis 18:00 & mehr',
      );
      expect(requests, 2);
    },
  );

  test('rejects changed numbers and provider errors instead of showing unsafe output', () async {
    var requests = 0;
    final translator = NoticeTranslator(
      client: MockClient((request) async {
        requests++;
        return http.Response(
          jsonEncode({
            'responseStatus': 200,
            'responseData': {'translatedText': 'Bis 19:00'},
          }),
          200,
        );
      }),
    );
    expect(await translator.translate('de', 'Fino alle 18:00'), isNull);
    expect(await translator.translate('de', 'Fino alle 18:00'), isNull);
    expect(requests, 1);
    expect(translator.cached('de', 'Fino alle 18:00'), isNull);
  });

  test(
    'does not send unsupported languages or excessively long text',
    () async {
      final translator = NoticeTranslator(
        client: MockClient((_) async => throw StateError('unexpected request')),
      );
      expect(await translator.translate('it', 'Testo'), isNull);
      expect(await translator.translate('de', 'x' * 10001), isNull);
    },
  );

  testWidgets('only published notices are translated and editorial text wins', (
    tester,
  ) async {
    var requests = 0;
    final translator = NoticeTranslator(
      client: MockClient((request) async {
        requests++;
        return http.Response(
          jsonEncode({
            'responseStatus': 200,
            'responseData': {'translatedText': 'Haltestelle geschlossen'},
          }),
          200,
        );
      }),
    );
    final language = AppLanguage.forTesting(
      automatic: true,
      translator: translator,
    );
    await language.select('de');
    final draft = ServiceAlert.fromJson({
      'title': 'Fermata chiusa',
      'isPublished': false,
    });
    expect(language.alertField(draft, 'title', draft.title), 'Fermata chiusa');
    await tester.pump();
    expect(requests, 0);
    final alert = ServiceAlert.fromJson({
      'title': 'Fermata chiusa',
      'isPublished': true,
    });
    expect(language.alertField(alert, 'title', alert.title), 'Fermata chiusa');
    expect(language.translationPending(alert, alert.title), isTrue);
    await tester.pumpAndSettle();
    expect(
      language.alertField(alert, 'title', alert.title),
      'Haltestelle geschlossen',
    );
    expect(language.isAutomatic(alert, 'title', alert.title), isTrue);
    expect(requests, 1);
    final reviewed = ServiceAlert.fromJson({
      'title': 'Fermata chiusa',
      'isPublished': true,
      'fieldTranslations': {
        'de': {
          'title': {'source': 'Fermata chiusa', 'text': 'Geprüfter Text'},
        },
      },
    });
    expect(
      language.alertField(reviewed, 'title', reviewed.title),
      'Geprüfter Text',
    );
    expect(language.isAutomatic(reviewed, 'title', reviewed.title), isFalse);
  });
}
