import 'package:flutter_test/flutter_test.dart';
import 'package:playlift/src/domain/shelf.dart';
import 'package:playlift/src/domain/workout.dart';
import 'package:playlift/src/motion/guide_motion.dart';
import 'package:playlift/src/state/feel.dart';
import 'package:playlift/src/state/workout_store.dart';

/// Workout [from] again, as a new workout [id].
Workout _copy(Workout from, String id) => Workout(
  id: id,
  title: from.title,
  cover: from.cover,
  exercises: from.exercises,
);

void main() {
  group('Deleting a workout', () {
    test(
      'it leaves the shelf, is kept, and Undo brings it back to its place',
      () {
        final saver = MemorySaver();
        final store = WorkoutStore(saver: saver);
        final before = store.order;
        store.remove('leg');
        expect(store.order, isNot(contains('leg')));
        expect(store.isRemoved('leg'), isTrue);
        expect(store.workouts.map((w) => w.id), contains('leg'));

        final kept = WorkoutStore.decode(saver.written!);
        expect(kept.order, store.order);
        expect(kept.isRemoved('leg'), isTrue);

        store.restore('leg', 1);
        expect(store.order, before);
        expect(store.isRemoved('leg'), isFalse);
      },
    );

    test('a new workout takes a deleted one\'s place', () {
      final store = WorkoutStore();
      final many = store.workouts.length;
      final place = store.coverOf('core');
      store.remove('core');
      store.put(_copy(store.workout('arm'), 'new'));
      expect(store.workouts.length, many);
      expect(store.coverOf('new'), place);
      expect(store.coverOf('core'), -1);
      expect(store.isRemoved('core'), isFalse);
      expect(store.order.first, 'new');
      store.put(_copy(store.workout('arm'), 'newer'));
      expect(store.coverOf('newer'), many);
      expect(store.workout('newer').id, 'newer');
    });

    test('there is always room for another workout', () {
      final saver = MemorySaver();
      final store = WorkoutStore(saver: saver);
      final before = store.workouts.length;
      for (var i = 0; i < 100; i++) {
        store.put(_copy(store.workout('arm'), store.newId()));
      }
      expect(store.order.toSet().length, before + 100);
      expect(WorkoutStore.decode(saver.written!).order, store.order);
    });

    test('the shelf closes the gap and opens it again', () {
      const shelf = Shelf(order: ['a', 'b', 'c'], focus: 1);
      final gone = shelf.remove('b');
      expect(gone.order, ['a', 'c']);
      expect(gone.front, 'c');
      final last = const Shelf(order: ['a', 'b'], focus: 1).remove('b');
      expect(last.onSpare, isTrue);
      final back = gone.restore('b', 1);
      expect(back.order, ['a', 'b', 'c']);
      expect(back.front, 'b');
    });
  });

  group('Feel', () {
    test(
      'Play and the autoplay click up, Done clicks down, − and + only tick',
      () {
        final out = RecordedFeel();
        final feel = Feel(out: out)
          ..cue(Cue.play)
          ..cue(Cue.done)
          ..cue(Cue.autoplay)
          ..cue(Cue.nudge);
        expect(out.heard, [
          'buzz play',
          'click up',
          'buzz done',
          'click down',
          'buzz autoplay',
          'click up',
          'buzz nudge',
        ]);
        feel.sound = false;
        out.heard.clear();
        feel.cue(Cue.done);
        expect(out.heard, ['buzz done']);
      },
    );

    test('the countdown ticks, and a rest over alone buzzes', () {
      final out = RecordedFeel();
      Feel(out: out)
        ..cue(Cue.countdown)
        ..cue(Cue.restOver);
      expect(out.heard, ['buzz countdown', 'tick', 'buzz restOver']);
    });

    test('the switches and the guide seen are kept', () async {
      final saver = MemorySaver();
      Feel(saver: saver)
        ..sound = false
        ..autoplay = false
        ..markAsked()
        ..markGuided();
      final kept = await Feel.load(saver);
      expect(kept.sound, isFalse);
      expect(kept.autoplay, isFalse);
      expect(kept.asked, isTrue);
      expect(kept.guided, isTrue);
    });
  });

  group('Guide', () {
    test('the last caption stays up', () {
      final pose = captionPose(guideMs + 2000);
      expect(pose['step'], 3);
      expect(pose['opacity'], 1);
    });

    test('the ghost goes Play, Done, rest, then Done again', () {
      expect(ghostPose(500)['face'], 0);
      expect(ghostPose(2000)['face'], 1);
      expect(ghostPose(4000)['face'], 2);
      expect(ghostPose(guideMs)['face'], 1);
    });
  });
}
