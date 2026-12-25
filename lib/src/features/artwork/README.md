# Motion artwork (trial)

Now playing's artwork: every exercise plays as moving shapes behind the player, like the animated
covers of a music app. It is procedural motion made by gerak, not video, so it follows the workout.
This is a trial for the owner to judge, not a finished feature.

## What carries over

Two things are never cut, only moved on by the next scene from wherever they are:

- **The plate**, in the workout's cover colour. The Library's cover lands as it.
- **The cream line**: a ring round the plate, the floor, a band, a beam, and the rest ring round the
  big button.

## What plays when

`Shot.of(session)` turns the session into what the artwork shows; two equal shots are one scene.

| Shot | Scene |
| --- | --- |
| `CoverShot`: waiting on Play | `CoverScene`: the plate, large, with the line round it |
| `SetShot`: a set plays | by `movementOf(exercise)`: `PressScene`, `PullScene` (up, in or down) or `HoldScene` |
| `RestShot` | `RestScene`: the line becomes the rest ring, which still drags to skip |
| `FinishedShot` | `CoverScene` on the dark ground |

An exercise counted in time is a hold. One that `movement.dart` doesn't list, the user's own
included, is a press. The big number is the set, as reps are only known at Done.

## What is here

| Folder | Holds |
| --- | --- |
| `domain/` | `Movement` and `Shot`. |
| `motion/` | `Cast` (the plate and the line), one file per scene, and `Artwork`, which changes scenes. |
| `state/` | `ArtworkStage`: the artwork's engine and canvas, and the reps' pace. |
| `ui/` | The painter, the printed grain, the colours, `ArtworkBackdrop` round Now playing, and `ArtworkPoster`, the still on each cover. |

To add a kind of movement, add it to `Movement`, write a `SetScene` for it, and the switches in
`artwork.dart` and `movement.dart` won't compile until it is handled.

## Where it reaches into the app

- `PlayliftApp` takes the dots as `grain`, made once in `main.dart` (`Grain.make()`).
- `NowPlayingScreen` sits in an `ArtworkBackdrop`, and `ArtworkRoom` stands where the plate was. The
  page reads the look in the ground's colours (`lookOnGround`); what stands over the page (sheets,
  dialogs, the menu) reads the app's own, by `LookChoice.ofApp`.
- `TripStage.plateBox` tells the flying cover where the plate is. `plateTilt` is 0.
- The rest ring in `set_controls.dart` is no longer drawn there; a hold's ring still is.

## Still open

- The tests don't compile: they build `PlayliftApp` without `grain`. None has been run on this, and
  the artwork has none of its own.
- Not tried in the Android app. The walks were in a phone-sized browser.
- Moko's place on Now playing is gone with the old plate stage, so waking Moko needs it put back.
- `Plate`, `PlateSheen` and `plate_motion.dart` are left from the old plate. `PlatePainter` still
  draws its face.
- Reduced motion stops the reps and the spreading grounds, but has not been checked.
- PLAN.md says "Real artwork for covers" is out of the prototype, and does not have this yet.
