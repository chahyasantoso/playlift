import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../../domain/history.dart';
import '../../look/look.dart';
import '../../motion/library_stage.dart';
import '../../motion/recent_motion.dart';
import '../../state/history_store.dart';
import '../../state/library_controller.dart';
import 'cover_face.dart';
import '../recent_sheet.dart';

/// How tall a Recently played card is, in px.
const recentCardHeight = 62.0;

/// The Library's Recently played shelf: the newest sessions as small cards, newest first. A
/// session just finished slides on at the front as the Library comes back, and the others make
/// room. Tap a card to see that session's sets.
class RecentShelf extends StatefulWidget {
  const RecentShelf({super.key});

  @override
  State<RecentShelf> createState() => _RecentShelfState();
}

class _RecentShelfState extends State<RecentShelf> {
  late final HistoryStore _history = context.read<HistoryStore>();
  late final LibraryStage _stage = context.read<LibraryController>().stage;

  /// The shelf as it was last drawn: each session's serial and its place.
  Map<int, int> _places = {};
  late List<PastSession> _shelf;

  @override
  void initState() {
    super.initState();
    _shelf = _history.shelf;
    _places = _placesOf(_shelf);
    for (final MapEntry(key: serial, value: place) in _places.entries) {
      _stage.recentPut(_card(serial), place);
    }
    _history.addListener(_changed);
  }

  @override
  void dispose() {
    _history.removeListener(_changed);
    super.dispose();
  }

  static Map<int, int> _placesOf(List<PastSession> shelf) => {
    for (var i = 0; i < shelf.length; i++) shelf[i].serial: i,
  };

  /// A session's card: the same one while it stays on the shelf, as the newest are numbered one
  /// after another and the shelf shows no more than [shelfSessions].
  static int _card(int serial) => serial % shelfSessions;

  /// The history changed: sessions new to the shelf slide on, and the rest glide to their new
  /// places, before the shelf is drawn again.
  void _changed() {
    final shelf = _history.shelf;
    final places = _placesOf(shelf);
    final after = _history.revealAfter;
    var arrived = 0;
    for (final MapEntry(key: serial, value: place) in places.entries) {
      switch (_places[serial]) {
        case null:
          _stage.recentEnter(_card(serial), place, after + arrived++ * 90);
        case final was when was != place:
          _stage.recentMove(_card(serial), place, after);
        default:
      }
    }
    setState(() {
      _shelf = shelf;
      _places = places;
    });
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final now = _history.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          child: Text(
            look.loud('Recently played'),
            style: look.body.copyWith(
              color: look.dim,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
        ),
        SizedBox(
          height: recentCardHeight,
          child: _shelf.isEmpty
              ? const _Empty()
              : SingleChildScrollView(
                  key: const ValueKey<String>('recent shelf'),
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: 48 + _shelf.length * recentStep - recentGap,
                    height: recentCardHeight,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        for (final session in _shelf)
                          Positioned(
                            key: ValueKey<int>(session.serial),
                            left: 24,
                            top: 0,
                            width: recentCardWidth,
                            height: recentCardHeight,
                            child: Moved(
                              node: _stage.node(
                                'recent card ${_card(session.serial)}',
                              ),
                              child: Moved(
                                node: _stage.node(
                                  'recent card ${_card(session.serial)} in',
                                ),
                                child: _Card(session: session, now: now),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

/// One past session on the shelf: its cover's colour, its title, and when, how long and how many
/// sets.
class _Card extends StatelessWidget {
  final PastSession session;
  final DateTime now;

  const _Card({required this.session, required this.now});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final cover = Color(session.cover);
    return GestureDetector(
      key: ValueKey<String>('recent ${session.serial}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => showRecentSheet(context, session),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: look.surface,
          borderRadius: BorderRadius.circular(look.radius),
          border: Border.all(color: look.line),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: cover,
                borderRadius: BorderRadius.circular(look.radius * 0.6),
              ),
              child: Text(
                look.loud(session.title.characters.first),
                style: look.display.copyWith(
                  color: CoverFace.inkOn(cover),
                  fontSize: 22,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    look.loud(session.title),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: look.body.copyWith(
                      color: look.ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${dayOf(session.finishedAt, now)} · ${minutes(session.ms)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: look.body.copyWith(color: look.dim, fontSize: 11),
                  ),
                  Text(
                    '${session.sets} sets · ${session.reps} reps',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: look.body.copyWith(color: look.dim, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The shelf before any workout was finished.
class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        key: const ValueKey<String>('recent empty'),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(look.radius),
          border: Border.all(color: look.line),
        ),
        child: Text(
          'Finish a workout and it shows up here.',
          style: look.body.copyWith(color: look.dim, fontSize: 12),
        ),
      ),
    );
  }
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// The day [at] was, as the shelf says it seen from [now]: Today, Yesterday, or the date.
String dayOf(DateTime at, DateTime now) {
  final day = DateTime(at.year, at.month, at.day);
  final today = DateTime(now.year, now.month, now.day);
  return switch (today.difference(day).inHours) {
    <= 0 => 'Today',
    <= 24 => 'Yesterday',
    _ => '${_months[at.month - 1]} ${at.day}',
  };
}

/// [ms] as whole minutes, at least one: "24 min".
String minutes(int ms) => '${(ms / 60000).round().clamp(1, 999)} min';

/// [ms] as minutes and seconds: "0:41".
String clock(int ms) {
  final s = (ms / 1000).round();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}
