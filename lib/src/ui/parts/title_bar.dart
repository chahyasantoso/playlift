import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app_version.dart';
import '../../look/look.dart';

/// A screen's top bar: a small [eyebrow] over its [title], an optional [leading] button before
/// them (such as Back), and its More menu after them.
class TitleBar extends StatelessWidget {
  final String eyebrow;
  final String title;
  final Widget? leading;
  final Widget? menu;

  const TitleBar({
    super.key,
    required this.eyebrow,
    required this.title,
    this.leading,
    this.menu,
  });

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final leading = this.leading;
    final menu = this.menu;
    return Padding(
      padding: EdgeInsets.fromLTRB(leading == null ? 20 : 4, 6, 6, 0),
      child: Row(
        children: [
          ?leading,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(look.loud(eyebrow), style: look.caption),
                Text(
                  look.loud(title),
                  style: look.display.copyWith(fontSize: 22, color: look.ink),
                ),
              ],
            ),
          ),
          ?menu,
        ],
      ),
    );
  }
}

/// A screen's More menu (⋯): [items] (each a choice's name), with Look first, which switches to
/// the next look, and the build's version and commit last ([appBuild]). [onSelected] gets every
/// other choice.
class MoreMenu extends StatelessWidget {
  final List<PopupMenuEntry<String>> items;
  final ValueChanged<String>? onSelected;

  const MoreMenu({super.key, this.items = const [], this.onSelected});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final looks = context.read<LookChoice>();
    return PopupMenuButton<String>(
      key: const ValueKey<String>('menu'),
      tooltip: 'More',
      icon: Icon(Icons.more_horiz, color: look.ink),
      onSelected: (choice) =>
          choice == 'look' ? looks.next() : onSelected?.call(choice),
      itemBuilder: (context) => [
        PopupMenuItem(
          key: const ValueKey<String>('menu look'),
          value: 'look',
          child: Text('Look: ${looks.following.name}'),
        ),
        ...items,
        const PopupMenuDivider(),
        // Which build this is, so a phone shows exactly what it runs.
        PopupMenuItem(
          key: const ValueKey<String>('menu version'),
          enabled: false,
          height: 32,
          child: Text(
            appBuild,
            style: look.body.copyWith(color: look.dim, fontSize: 12),
          ),
        ),
      ],
    );
  }
}
