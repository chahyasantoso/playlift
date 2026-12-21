import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playlift/src/app_version.dart';
import 'package:playlift/src/look/look.dart';
import 'package:playlift/src/look/looks.dart';
import 'package:playlift/src/ui/parts/title_bar.dart';
import 'package:provider/provider.dart';

void main() {
  test('the version shown is the one in pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version = RegExp(r'^version:\s*(\S+)', multiLine: true)
        .firstMatch(pubspec)!
        .group(1);
    expect(appVersion, version);
    expect(appBuild, startsWith('Playlift $version · '));
  });

  testWidgets('the More menu ends with the build, which cannot be picked', (
    tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => LookChoice(looks),
        child: const MaterialApp(
          home: Scaffold(body: Center(child: MoreMenu())),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey<String>('menu')));
    await tester.pumpAndSettle();
    expect(find.text(appBuild), findsOneWidget);
    // Built without COMMIT, as tests are.
    expect(appBuild, endsWith(' · dev'));
    await tester.tap(find.text(appBuild), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text(appBuild), findsOneWidget, reason: 'the menu stays open');
  });
}
