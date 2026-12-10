import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_lines/i18n/app_language.dart';
import 'package:master_lines/ui/admin_stops_panel.dart';

void main() {
  testWidgets('cerca per alias, rinomina e unisce le fermate scelte', (
    tester,
  ) async {
    final language = AppLanguage.forTesting();
    addTearDown(language.dispose);
    final calls = <List<String>>[];
    await tester.pumpWidget(
      LanguageScope(
        language: language,
        child: MaterialApp(
          home: Scaffold(
            body: AdminStopsPanel(
              registry: const {
                'duomo': (id: 'duomo', name: 'Piazza Duomo'),
                'vecchia piazza': (id: 'duomo', name: 'Piazza Duomo'),
                'stazione': (id: 'stazione', name: 'Stazione'),
              },
              lines: const [],
              onRename: (id, name) async => calls.add(['rename', id, name]),
              onMerge: (keep, drop) async => calls.add(['merge', keep, drop]),
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'vecchia');
    await tester.pumpAndSettle();
    expect(find.text('Piazza Duomo'), findsOneWidget);
    expect(find.text('Stazione'), findsNothing);

    Future<void> select(String id) async {
      await tester.tap(find.byKey(const ValueKey('stop-menu-duomo')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byWidgetPredicate(
          (widget) => widget is PopupMenuItem<String> && widget.value == id,
        ),
      );
      await tester.pumpAndSettle();
    }

    await select('rename');
    await tester.enterText(find.byType(TextFormField), 'Piazza del Duomo');
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();

    await select('merge');
    await tester.tap(find.byKey(const ValueKey('merge-stop-choice')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stazione').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();

    expect(calls, [
      ['rename', 'duomo', 'Piazza del Duomo'],
      ['merge', 'stazione', 'duomo'],
    ]);
  });
}
