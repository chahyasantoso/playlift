import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:playlift/app.dart';
import 'package:playlift/src/features/moko/state/moko_growth.dart';

import '../../support/done_tests.dart';
import '../../support/history_tests.dart';
import '../../support/library_tests.dart';
import '../../support/player_tests.dart';

/// Moko is dormant, but kept working: the whole trip to Done with Moko on, where it hops across
/// with the cover, lifts with each set, and on Done reaches a new level and evolves (it starts
/// near its next form). Its pictures come from the files on disk (`loadAppFonts`), since the app
/// bundles none while Moko sleeps.
void main() {
  final phone = phones[1];

  testWidgets('A whole trip to Done with Moko on', (tester) async {
    await loadAppFonts(tester);
    late MokoGrowth growth;
    final report = await checkScene(
      tester,
      () {
        growth = MokoGrowth();
        return PlayliftApp(
          reduced: false,
          moko: true,
          growth: growth,
          history: seededHistory(),
        );
      },
      doneWalk,
      size: phone.size,
      padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
      allowOverlap: {
        ...libraryOverlap,
        ...playOverlap,
        ...tripOverlap,
        ...doneOverlap,
        ...recentOverlap,
      },
      sheet: sheetPath('done_moko'),
    );
    expect(report.errors, isEmpty, reason: '$report');
    expect(report.clean, isTrue, reason: '$report');
    expect(growth.finished, 1);
    expect(growth.level, greaterThan(4));
  });
}
