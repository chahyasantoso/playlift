import 'dart:math' as math;

import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../look/look.dart';
import '../motion/library_stage.dart';
import '../domain/workout.dart';
import '../state/library_controller.dart';
import '../state/playing.dart';
import '../features/moko/moko_feature.dart';
import '../features/moko/ui/moko_library_stage.dart';
import 'parts/accent_button.dart';
import 'parts/cover_flow.dart';
import 'parts/mini_player.dart';
import 'parts/recent_shelf.dart';
import '../motion/motion_stage.dart';
import 'parts/title_bar.dart';
import 'parts/undo_bar.dart';

/// The Library: (when Moko is on, Moko on its small stage at the top,) the workouts as a 3D cover flow in the middle,
/// the front workout's title, changing letter by letter as the covers go by, and the Recently
/// played shelf at the bottom, whose cards open a past session's details.
class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final stage = context.read<LibraryStage>();
    return Material(
      color: look.page,
      child: Stack(
        children: [
          // Steps back while a past session's details are up.
          Moved(
            node: stage.node('recent behind'),
            child: SafeArea(
              child: Column(
                children: [
                  const _TopBar(),
                  // Moko on its stage, when Moko is on (a dormant feature).
                  if (MokoFeature.of(context)) const MokoLibraryStage(),
                  Expanded(
                    child: Stack(
                      children: [
                        // As tall as it is with the mini player up, whether it is or not: the
                        // covers keep one size, and their pictures, and lifted they stop short
                        // of the top bar.
                        Positioned.fill(
                          top: miniRoom / 2,
                          bottom: miniRoom / 2,
                          child: Moved(
                            node: stage.node('mini lift covers'),
                            child: LayoutBuilder(
                              builder: (context, box) => CoverFlow(
                                size: math.min(
                                  math.min(
                                    box.maxWidth * 0.6,
                                    box.maxHeight * 0.82,
                                  ),
                                  250,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const Align(
                          alignment: Alignment.topCenter,
                          child: _EditButton(),
                        ),
                      ],
                    ),
                  ),
                  // Shifts up to make room for the mini player, rather than being laid out again.
                  Moved(
                    node: stage.node('mini lift'),
                    child: const Column(
                      children: [
                        _FrontTitle(),
                        SizedBox(height: 18),
                        RecentShelf(),
                        SizedBox(height: 18),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // The workout in progress, when there is one; it steps back with the page.
          Positioned.fill(
            child: Moved.mirror(
              node: stage.node('recent behind'),
              child: const SafeArea(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: MiniPlayer(),
                ),
              ),
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(top: false, child: _UndoBar()),
          ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    // Watched, so the menu is about the workout at the front as it opens.
    final library = context.watch<LibraryController>();
    final front = library.holding ? null : library.front;
    final playing = context.select<Playing, String?>(
      (playing) => playing.live?.session.workout.id,
    );
    Widget words(String text) =>
        Text(text, maxLines: 1, overflow: TextOverflow.ellipsis);
    return TitleBar(
      eyebrow: 'Library',
      title: 'Your workouts',
      menu: MoreMenu(
        onSelected: (choice) => switch (choice) {
          'new' => library.create(),
          'edit' => library.editFront(),
          'delete' => library.deleteFront(),
          _ => null,
        },
        items: [
          PopupMenuItem(
            key: const ValueKey<String>('menu new'),
            value: 'new',
            child: words('New workout'),
          ),
          if (front != null) ...[
            PopupMenuItem(
              key: const ValueKey<String>('menu edit'),
              value: 'edit',
              child: words('Edit ${front.title}'),
            ),
            // The workout in progress can't be deleted until it ends.
            PopupMenuItem(
              key: const ValueKey<String>('menu delete'),
              value: 'delete',
              enabled: playing != front.id,
              child: words(
                playing == front.id
                    ? '${front.title} is playing now'
                    : 'Delete ${front.title}',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Edit, over the lifted cover: it opens that workout in the editor. It pops up while a cover is
/// held, and sinks away when it is put down.
/// Over a held cover: Edit, and Delete, which asks once ("Delete it?") before it deletes.
class _EditButton extends StatefulWidget {
  const _EditButton();

  @override
  State<_EditButton> createState() => _EditButtonState();
}

class _EditButtonState extends State<_EditButton> {
  /// Whether Delete was tapped once and now asks to be sure.
  bool _asking = false;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final library = context.read<LibraryController>();
    // Only the held cover matters here: the buttons are not built again as the covers slide by.
    final held = context.select<LibraryController, Workout?>(
      (library) => library.held,
    );
    final shown = held != null;
    if (!shown) _asking = false;
    // The workout in progress can't be deleted until it ends.
    final playing =
        shown && context.watch<Playing>().live?.session.workout.id == held.id;
    final style = look.body.copyWith(fontWeight: FontWeight.w800);
    // The buttons rise and fade on their own node, as the stage moves it.
    return Moved(
      node: library.stage.node('edit button'),
      child: IgnorePointer(
        ignoring: !shown,
        child: Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AccentButton(
                key: const ValueKey<String>('edit workout'),
                text: 'Edit',
                icon: Icons.edit,
                onPressed: library.edit,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                minimumSize: const Size(48, 40),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                key: ValueKey<String>(
                  _asking ? 'confirm delete' : 'delete workout',
                ),
                onPressed: playing
                    ? null
                    : () {
                        if (_asking) {
                          _asking = false;
                          library.delete();
                        } else {
                          setState(() => _asking = true);
                        }
                      },
                style: TextButton.styleFrom(
                  backgroundColor: _asking ? look.ink : look.surface,
                  foregroundColor: _asking ? look.page : look.ink,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  minimumSize: const Size(48, 40),
                ),
                icon: const Icon(Icons.delete_outline, size: 16),
                label: Text(
                  look.loud(
                    playing
                        ? 'Playing now'
                        : _asking
                        ? 'Delete it?'
                        : 'Delete',
                  ),
                  style: style.copyWith(color: _asking ? look.page : look.ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// After a workout is deleted: its name and Undo, for a few seconds, along the bottom.
class _UndoBar extends StatelessWidget {
  const _UndoBar();

  @override
  Widget build(BuildContext context) {
    final library = context.read<LibraryController>();
    // Not built again as the covers slide by, only as a workout is deleted or brought back.
    final deleted = context.select<LibraryController, Workout?>(
      (library) => library.deleted,
    );
    return UndoBar(
      node: library.stage.node('undo bar'),
      text: switch (deleted) {
        final deleted? => 'Deleted ${deleted.title}',
        null => null,
      },
      undoKey: 'undo delete',
      onUndo: library.undo,
    );
  }
}

/// The front workout's title, and what a tap or a hold does.
class _FrontTitle extends StatelessWidget {
  const _FrontTitle();

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final library = context.watch<LibraryController>();
    final front = library.front;
    final title = front?.title ?? 'New workout';
    final counts = switch (front) {
      final front? =>
        '${front.exercises.length} exercises · '
            '${front.exercises.fold(0, (sum, e) => sum + e.sets)} sets',
      null => 'An empty album',
    };
    final hint = library.holding
        ? 'Drag to move it · or edit or delete it'
        : front == null
        ? 'Tap the cover to make a workout'
        : 'Tap the cover to play · hold it to move or edit it';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          SizedBox(
            height: 50,
            child: SwapText(
              look.loud(title),
              engine: context.read<MotionStage>().engine,
              reduced: context.read<MotionStage>().reduced,
              name: 'title letter',
              style: look.display.copyWith(fontSize: 42, color: look.ink),
            ),
          ),
          const SizedBox(height: 6),
          Text(look.loud(counts), style: look.body.copyWith(color: look.dim)),
          const SizedBox(height: 14),
          Text(
            hint,
            key: const ValueKey<String>('library hint'),
            style: look.body.copyWith(
              color: library.holding ? look.ink : look.dim,
              fontWeight: library.holding ? FontWeight.w700 : null,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
