// Shared top bar for the main pages: menu button (opens the side drawer), the
// RevYne mark, the notification bell and the owner's photo. Every tab page uses
// it so the menu is always one tap away. Pushed pages, which keep a back arrow,
// use [MenuAction] in their AppBar instead.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/i18n/app_language.dart';
import '../../core/widgets/ui.dart';
import '../notifications/notifications_screen.dart';
import '../profile/user_avatar.dart';
import 'home_shell.dart' show shellScaffoldKey;

class AppHeader extends ConsumerWidget {
  const AppHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Row(
        children: [
          const MenuAction(),
          const BrandMark(),
          const Spacer(),
          const NotificationBell(),
          const SizedBox(width: 4),
          Semantics(
            button: true,
            label: trWatch(ref, 'nav.account'),
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => context.go(Routes.account),
              child: const SizedBox(width: 48, height: 48, child: Center(child: UserAvatar(size: 40))),
            ),
          ),
        ],
      );
}

/// The menu button on its own (used in AppBars and in [AppHeader]).
class MenuAction extends StatelessWidget {
  const MenuAction({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
        key: const Key('home-menu'),
        tooltip: 'Main menu',
        icon: const Icon(Icons.menu_rounded),
        onPressed: () => shellScaffoldKey.currentState?.openDrawer(),
      );
}
