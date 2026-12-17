import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_lines/ui/reveal.dart';

void main() {
  testWidgets('il testo entra una volta sola quando diventa visibile', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    var starts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: SingleChildScrollView(
          controller: scroll,
          child: Column(
            children: [
              const SizedBox(height: 850),
              Reveal(onShown: () => starts++, child: const Text('Linee')),
              const SizedBox(height: 300),
            ],
          ),
        ),
      ),
    );
    expect(starts, 0);
    scroll.jumpTo(450);
    await tester.pump();
    expect(starts, 1);
    await tester.pumpAndSettle();
    scroll.jumpTo(0);
    await tester.pump();
    scroll.jumpTo(450);
    await tester.pump();
    expect(starts, 1);
  });

  testWidgets('movimento ridotto mostra subito il testo', (tester) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: Reveal(child: SizedBox()),
      ),
    );
    expect(
      tester.widget<FadeTransition>(find.byType(FadeTransition)).opacity.value,
      1,
    );
    expect(tester.hasRunningAnimations, isFalse);
  });
}
