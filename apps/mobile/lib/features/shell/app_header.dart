// Shared top bar for the main pages: menu button (opens the side drawer), the
// RevYne mark, the notification bell and the owner's photo. Every tab page uses
// it so the menu is always one tap away. Pushed pages, which keep a back arrow,
// use [MenuAction] in their AppBar instead.
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/widgets/ui.dart';
import '../notifications/notifications_screen.dart';
import '../profile/user_avatar.dart';
import 'home_shell.dart' show shellScaffoldKey;

class AppHeader extends StatelessWidget {
  const AppHeader({super.key});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          const MenuAction(),
          const BrandMark(),
          const Spacer(),
          const NotificationBell(),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: () => context.go(Routes.account),
            child: const UserAvatar(size: 40),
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
        tooltip: 'Menu',
        icon: const Icon(Icons.menu_rounded),
        onPressed: () => shellScaffoldKey.currentState?.openDrawer(),
      );
}
