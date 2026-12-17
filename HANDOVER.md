# Playlift: handover

Read this first, then PLAN.md. Update this file at the end of every milestone.

## Status (2026-12-17, Jakarta)

- Done: the private repo, PLAN.md, this file, the README. The user agreed the plan on Dec 17
  ("push the plan and start").
- Next: milestone 1, Now playing (see PLAN.md, "Milestones"). In progress.

## How the user works

- Plan first: show a short plan and wait for an OK before editing. A new ask goes into PLAN.md
  first and is shown again.
- One milestone at a time. At the end of each, show the reel and the contact sheets, and stop for
  their yes before starting the next.
- Portrait phones only. Material widgets on every screen (`package:material_ui/material_ui.dart`).
- Commit and push only when asked.
- Write files with the file tools, not shell heredocs (Git Bash on Windows breaks them).
- They run the app on their PC (Windows) and an Android phone; gerak-flutter is cloned at
  `C:\Data\dev\gerak-flutter`.

## How to run (once milestone 1 lands)

```sh
flutter pub get
flutter run                     # Android phone, or -d windows for the 412x892 window
flutter test                    # unit, widget, scene check and reel tests
flutter analyze
dart run gerak_flutter:check lib/src/motion/<file>.dart tool/<file>.json --name <fn> --text
flutter test --dart-define=REEL=true   # 30 fps reels into build/reel/
```

To work on gerak and Playlift together, add a `pubspec_overrides.yaml` (ignored by git):

```yaml
dependency_overrides:
  gerak:
    path: ../gerak-flutter/packages/gerak
  gerak_flutter:
    path: ../gerak-flutter/packages/gerak_flutter
```

## Notes for the next session

- gerak-flutter is a git dependency on `main` (merged shop work, `9c5e246` when the plan was
  agreed); `pubspec.lock` records the exact commit.
- The shop example (`packages/gerak_flutter/examples/shop` on `main`) is the model for
  structure, test helpers (`test/support/shop_tests.dart`: the three phones, `checkScene` walks,
  `expectTripReel`) and the rolling digits (`ui/parts/rolling_price.dart`).
- The helix example has the bent-mesh curved cards (`ui/curved/curved_card_layer.dart`) and the
  helix list; the lists example has a cover flow on a `ListView` (`ui/cover_section.dart`).
- The cloud has no GPU, so nothing drawn by flutter_scene shows in cloud checks. That is why Moko
  starts as a widget creature on a 2D rig (PLAN.md, "The creature in the prototype").
- Flutter is not installed in a fresh cloud container; install it before milestone 1.
