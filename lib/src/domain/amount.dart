/// [seconds] as a clock in plain text: "0:41".
String clockText(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

/// What a set was, or is to be: its reps ("12"), or how long it is held when [timed] ("0:45").
String countText(int count, {required bool timed}) =>
    timed ? clockText(count) : '$count';

/// [reps] and [held] seconds added up, for a line of text: "45 reps · 3:52 held". Only the kinds
/// there are; "0 reps" when there is neither.
String talliedText({required int reps, required int held}) => [
  if (reps > 0 || held == 0) '$reps reps',
  if (held > 0) '${clockText(held)} held',
].join(' · ');
