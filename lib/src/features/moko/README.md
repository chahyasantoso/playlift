# Moko (dormant)

Moko, the ember cub that grows with each finished workout, is switched off. Everything that is only
Moko's lives here, so it can be woken again or dropped in one place.

## Waking it

1. Put the `assets/moko/` lines back in `pubspec.yaml` (they are commented out there).
2. Build with `--dart-define=PLAYLIFT_CREATURE=true`:

   ```sh
   flutter run --dart-define=PLAYLIFT_CREATURE=true
   ```

   or pass `PlayliftApp(moko: true)`. Growth then loads from, and saves to, `playlift.moko` again.

## What is here

| Folder | Holds |
| --- | --- |
| `moko_feature.dart` | The switch (`mokoOnByDefault`) and `MokoFeature`, provided above every screen. |
| `domain/` | `MokoStage`: the four forms and the levels they start at. |
| `state/` | `MokoGrowth`: level, points and finished workouts, and the `Gain` a workout gives. |
| `motion/` | Moko's rig and moves (`mokoWith`), returned as typed `MokoInputs`; `MokoInputs.asleep()` takes the same calls and does nothing. |
| `ui/` | The 3D body (flutter_scene), the 2.5D fallback, the evolution, the Library's stage, Done's level row and glow. |

Moko's art is made by `tool/moko/*.py` (headless Blender) into `assets/moko/`.

## Where Moko reaches into the app

Each of these checks the switch, and does nothing Moko's while it is off:

- `lib/main.dart`: loads the growth and starts the 3D body and pictures.
- `lib/app.dart`: provides `MokoFeature` and `MokoGrowth`, and passes `moko:` to the stages.
- `LibraryStage`, `PlayerStage`: `mokoWith` or `MokoInputs.asleep()`.
- `TripStage` and `TripLayer`: Moko hops across only when on.
- `PlayerController`: adds the workout's reps to the growth (`gain` stays null while off).
- `LibraryScreen` (`MokoLibraryStage`), `NowPlayingScreen` (Moko in front of the plate, the glow,
  `EvolvingMoko`), `DonePanel` (`MokoLevelRow`).
- `done_motion.dart` keeps the level bar's and evolution's moves; with no gain they never play.
  `EvolveName` (in `ui/moko_evolve.dart`) also shows Done's "new best" line, Moko or not.

## Tests

`test/features/moko/`: the forms, the growth, the pose, and the whole trip to Done with Moko on
(`moko_app_test.dart`, which loads the pictures from disk since the app no longer bundles them).
