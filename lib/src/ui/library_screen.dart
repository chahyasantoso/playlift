import 'dart:math' as math;

import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../look/look.dart';
import '../motion/library_stage.dart';
import '../state/library_controller.dart';
import '../features/moko/moko_feature.dart';
import '../features/moko/ui/moko_library_stage.dart';
import 'parts/cover_flow.dart';
import 'parts/recent_shelf.dart';
import 'parts/split_title.dart';

/// The Library: (when Moko is on, Moko on its small stage at the top,) the workouts as a 3D cover flow in the middle,
/// the front workout's title, changing letter by letter as the covers go by, and the Recently
/// played shelf at the bottom, whose cards open a past session's details.
class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Material(
      color: look.page,
      child: Stack(
        children: [
          // Steps back while a past session's details are up.
          Moved(
            node: context.read<LibraryStage>().node('recent behind'),
            child: SafeArea(
              child: Column(
                children: [
                  const _TopBar(),
                  // Moko on its stage, when Moko is on (a dormant feature).
                  if (MokoFeature.of(context)) const MokoLibraryStage(),
                  Expanded(
                    child: Stack(
                      children: [
                        Positioned.fill(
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
                        const Align(
                          alignment: Alignment.topCenter,
                          child: _EditButton(),
                        ),
                      ],
                    ),
                  ),
                  const _FrontTitle(),
                  const SizedBox(height: 18),
                  const RecentShelf(),
                  const SizedBox(height: 18),
                ],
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
    final look = Look.of(context);
    final looks = context.read<LookChoice>();
    final next =
        looks.looks[(looks.looks.indexOf(look) + 1) % looks.looks.length];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 6, 0),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  look.loud('Library'),
                  style: look.body.copyWith(color: look.dim, fontSize: 11),
                ),
                Text(
                  look.loud('Your workouts'),
                  style: look.display.copyWith(fontSize: 22, color: look.ink),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            key: const ValueKey<String>('menu'),
            tooltip: 'More',
            icon: Icon(Icons.more_horiz, color: look.ink),
            onSelected: (choice) => choice == 'look' ? looks.next() : null,
            itemBuilder: (context) => [
              PopupMenuItem(
                key: const ValueKey<String>('menu look'),
                value: 'look',
                child: Text('Look: ${next.name}'),
              ),
            ],
          ),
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
    final library = context.watch<LibraryController>();
    final shown = library.holding;
    if (!shown) _asking = false;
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
              TextButton.icon(
                key: const ValueKey<String>('edit workout'),
                onPressed: library.edit,
                style: TextButton.styleFrom(
                  backgroundColor: look.accent,
                  foregroundColor: look.onAccent,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  minimumSize: const Size(48, 40),
                ),
                icon: const Icon(Icons.edit, size: 16),
                label: Text(
                  look.loud('Edit'),
                  style: style.copyWith(color: look.onAccent),
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                key: ValueKey<String>(
                  _asking ? 'confirm delete' : 'delete workout',
                ),
                onPressed: () {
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
                  look.loud(_asking ? 'Delete it?' : 'Delete'),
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
    final look = Look.of(context);
    final library = context.watch<LibraryController>();
    final deleted = library.deleted;
    return Moved(
      node: library.stage.node('undo bar'),
      child: IgnorePointer(
        ignoring: deleted == null,
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          padding: const EdgeInsets.fromLTRB(18, 6, 6, 6),
          decoration: BoxDecoration(
            color: look.ink,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  deleted == null ? '' : 'Deleted ${deleted.title}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: look.body.copyWith(
                    color: look.page,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                key: const ValueKey<String>('undo delete'),
                onPressed: library.undo,
                style: TextButton.styleFrom(foregroundColor: look.accentMark),
                child: Text(
                  look.loud('Undo'),
                  style: look.body.copyWith(
                    color: look.accentMark,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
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
            child: SplitTitle(
              look.loud(title),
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
