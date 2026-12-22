/// Which build of Playlift this is, so a phone shows exactly what it runs.
library;

/// The version in `pubspec.yaml`; `test/app_version_test.dart` keeps the two the same.
const appVersion = '0.1.0+1';

/// The short git commit the build was made from, passed in with
/// `--dart-define=COMMIT=$(git rev-parse --short HEAD)`; "dev" when it was not.
const appCommit = String.fromEnvironment('COMMIT', defaultValue: 'dev');

/// Whether gerak's performance overlay shows (frames a second, the slowest frame, what is awake):
/// only in a build made with `--dart-define=PERF=true`, to look for stutter on a phone.
const perfOverlay = bool.fromEnvironment('PERF');

/// The line the More menu ends with: "Playlift 0.1.0+1 · f76cfd3".
const appBuild = 'Playlift $appVersion · $appCommit';
