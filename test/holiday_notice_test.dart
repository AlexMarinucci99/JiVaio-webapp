import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_lines/i18n/app_language.dart';
import 'package:master_lines/ui/holiday_notice.dart';

void main() {
  testWidgets('avviso visibile a Natale e assente in un giorno ordinario', (
    tester,
  ) async {
    final language = AppLanguage.forTesting();
    addTearDown(language.dispose);
    Widget page(int day) => LanguageScope(
      language: language,
      child: MaterialApp(
        home: Scaffold(
          body: HolidayNotice(clock: () => DateTime.utc(2026, 12, day, 12)),
        ),
      ),
    );
    await tester.pumpWidget(page(25));
    expect(find.textContaining('Oggi è Natale'), findsOneWidget);
    expect(find.byType(TextButton), findsOneWidget);
    await tester.pumpWidget(page(10));
    expect(find.byType(TextButton), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
