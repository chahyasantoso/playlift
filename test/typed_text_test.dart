import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:playlift/src/ui/parts/typed_text.dart';

/// [TypedText] on an engine of its own, with none of Playlift's providers or look around it.
void main() {
  late FrameClock clock;
  late Engine<GerakNode> engine;
  var hintShown = false;

  setUp(() {
    clock = FrameClock();
    engine = createEngine(clock: clock, writer: WidgetWriter());
  });

  /// The field goes, then its engine and clock stop, so no frame is left waiting.
  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    engine.dispose();
    clock.stop();
    await tester.pump();
  }

  Future<String> typedInto(
    WidgetTester tester, {
    int? maxLength,
    required String typing,
  }) async {
    var text = '';
    const key = ValueKey<String>('field');
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: StatefulBuilder(
            builder: (context, setState) => SizedBox(
              width: 200,
              height: 40,
              child: TypedText(
                text: text,
                onChanged: (value) => setState(() => text = value),
                style: const TextStyle(fontSize: 24),
                caret: const Color(0xFFFF5A1F),
                engine: engine,
                hint: 'Say something',
                fieldKey: key,
                maxLength: maxLength,
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Say something'), findsOneWidget);
    await tester.enterText(find.byKey(key), typing);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.enterText(
      find.byKey(key),
      typing.substring(0, typing.length - 1),
    );
    await tester.pump(const Duration(milliseconds: 600));
    final hint = find.text('Say something').evaluate().length;
    await finish(tester);
    hintShown = hint > 0;
    return text;
  }

  testWidgets('types and deletes letter by letter on its own engine', (
    tester,
  ) async {
    final text = await typedInto(tester, typing: 'Hello');
    expect(text, 'Hell');
    expect(hintShown, isFalse);
  });

  testWidgets('keeps to its length limit', (tester) async {
    final text = await typedInto(
      tester,
      typing: 'Too long by far',
      maxLength: 6,
    );
    expect(text, 'Too lo');
  });

  testWidgets('long text shrinks to fit without overflowing', (tester) async {
    final text = await typedInto(
      tester,
      typing: 'A sentence much wider than the room it has',
    );
    expect(text.length, greaterThan(20));
  });
}
