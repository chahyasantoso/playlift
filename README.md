# Playlift

A workout tracker that feels like a modern music player. A workout is an album, its exercises are
the tracks, and doing a set is playing a track.

Built with [gerak for Flutter](https://github.com/chahyasantoso/gerak-flutter) as a show-off app:
rich transitions, micro interactions and depth on every screen. The rule: Flutter owns the
container (pages, bottom sheets, text fields), gerak owns the motion.

Moko, the ember-cub creature that grows with each finished workout, is built but dormant: it is off
by default (`--dart-define=PLAYLIFT_CREATURE=true` wakes it; see
`lib/src/features/moko/README.md`).

Status: milestones 1 to 8 done (Now playing, Library, transitions, Done, editor, Moko, history,
polish), and since then: a workout keeps playing when you leave Now playing (mini player, saved
sessions, a buzz on a locked phone), your own exercises and exercises counted in time, any number of
workouts, and motion on the newest gerak. The queue, a past session's details and the editor's Add
are real bottom sheets. CI runs `flutter analyze` and `flutter test`. See [PLAN.md](PLAN.md) for the spec,
[HANDOVER.md](HANDOVER.md) for where it stands, and
[docs/gerak-feedback.md](docs/gerak-feedback.md) for what Playlift needs from gerak-flutter.
