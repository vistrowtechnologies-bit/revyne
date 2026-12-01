import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';
import 'app_drawer.dart';

/// The shell's Scaffold, which owns the side menu. Home has a Scaffold of its own,
/// so its menu button must open the drawer through this key.
final shellScaffoldKey = GlobalKey<ScaffoldState>();

void Function(Widget page)? _pushInShell;

/// Opens [page] inside the tab layout (the bottom tabs stay visible) on the
/// tab the owner is on. Used by the side menu, which sits outside the tabs.
/// Falls back to a normal push when no shell is mounted.
void pushInShell(BuildContext context, Widget page) {
  final push = _pushInShell;
  if (push != null) {
    push(page);
  } else {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }
}

/// Bottom navigation: Home · Reviews · [Get Reviews] · Google · Account.
/// Get Reviews is the raised gradient button — the app's main action.
///
/// Android Back: returns to the previously visited tab, then to Home, and on
/// Home needs a second press to exit. (Tabs keep no route history of their
/// own, so without this Back closed the app from any tab.) Sheets and pushed
/// screens sit above the shell and still close first.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final List<int> _history = [];
  DateTime? _lastBackOnHome;

  StatefulNavigationShell get _shell => widget.navigationShell;

  /// The current tab's own navigator, where pushed pages live.
  NavigatorState? get _tabNavigator => _shell.route.branches[_shell.currentIndex].navigatorKey.currentState;

  @override
  void initState() {
    super.initState();
    _pushInShell = (page) => _tabNavigator?.push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  void dispose() {
    _pushInShell = null;
    super.dispose();
  }

  void _go(int index) {
    final current = _shell.currentIndex;
    if (index != current) {
      _history
        ..remove(index)
        ..add(current);
    }
    _shell.goBranch(index, initialLocation: index == current);
  }

  void _onBack() {
    // An open side menu closes first, then a page on top of the tab, then tabs change.
    final scaffold = shellScaffoldKey.currentState;
    if (scaffold != null && scaffold.isDrawerOpen) {
      scaffold.closeDrawer();
      return;
    }
    // A page opened on top of this tab closes first; only then does Back change tabs.
    final tab = _tabNavigator;
    if (tab != null && tab.canPop()) {
      tab.pop();
      return;
    }
    if (_history.isNotEmpty) {
      _shell.goBranch(_history.removeLast());
      setState(() {});
      return;
    }
    if (_shell.currentIndex != 0) {
      _shell.goBranch(0);
      return;
    }
    final now = DateTime.now();
    if (_lastBackOnHome != null && now.difference(_lastBackOnHome!) < const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }
    _lastBackOnHome = now;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Press back again to exit'), duration: Duration(seconds: 2)));
  }

  /// Desktop / wide browser: left sidebar + centred content column.
  Widget _wide(BuildContext context, bool subPage) {
    final current = subPage ? -1 : _shell.currentIndex;
    Widget nav(int index, IconData icon, IconData activeIcon, String label) {
      final selected = current == index;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        child: Material(
          color: selected ? AppColors.violet50 : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _go(index),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(children: [
                Icon(selected ? activeIcon : icon, color: selected ? AppColors.violet : AppColors.muted, size: 22),
                const SizedBox(width: 14),
                Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.cardTitle, color: selected ? AppColors.violet : AppColors.ink)),
              ]),
            ),
          ),
        ),
      );
    }

    Widget link(IconData icon, String label, String route) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => context.go(route),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(children: [
                Icon(icon, color: AppColors.muted, size: 22),
                const SizedBox(width: 14),
                Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.cardTitle, color: AppColors.ink)),
              ]),
            ),
          ),
        );

    return Scaffold(
      body: Row(children: [
        Container(
          width: 248,
          decoration: BoxDecoration(color: Colors.white, border: Border(right: BorderSide(color: AppColors.line))),
          child: SafeArea(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Padding(padding: EdgeInsets.fromLTRB(24, 24, 24, 20), child: Align(alignment: Alignment.centerLeft, child: BrandMark())),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Material(
                  borderRadius: BorderRadius.circular(999),
                  child: Ink(
                    decoration: BoxDecoration(gradient: AppColors.brandGradient, borderRadius: BorderRadius.circular(999), boxShadow: AppShadows.glow),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => _go(2),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 13),
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(Icons.qr_code_2_rounded, color: Colors.white, size: 20),
                          SizedBox(width: 8),
                          Text('Get Reviews', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle)),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
              nav(0, Icons.home_outlined, Icons.home_rounded, 'Home'),
              nav(1, Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded, 'Reviews'),
              nav(3, Icons.edit_note_outlined, Icons.edit_note_rounded, 'Posts'),
              nav(4, Icons.photo_library_outlined, Icons.photo_library_rounded, 'Photos'),
              link(Icons.storefront_outlined, 'Google profile', Routes.google),
              link(Icons.person_outline_rounded, 'Account', Routes.account),
            ]),
          ),
        ),
        Expanded(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: _shell),
          ),
        ),
      ]),
    );
  }

  /// True on a page opened inside the Home tab that is not a tab itself
  /// (Manage Google Profile, Account: '/home/...'). No tab is highlighted there.
  bool _onSubPage(BuildContext context) {
    final uri = GoRouter.of(context).routeInformationProvider.value.uri;
    return uri.path.startsWith('/home/');
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild whenever the route changes so the highlight follows the location.
    return ListenableBuilder(
      listenable: GoRouter.of(context).routeInformationProvider,
      builder: (context, _) => _buildShell(context),
    );
  }

  Widget _buildShell(BuildContext context) {
    final subPage = _onSubPage(context);
    if (MediaQuery.sizeOf(context).width >= 900) return _wide(context, subPage);
    final current = subPage ? -1 : _shell.currentIndex;
    final navigationShell = _shell;

    Widget item(int index, IconData icon, IconData activeIcon, String label) {
      final selected = current == index;
      return Expanded(
        child: InkResponse(
          onTap: () => _go(index),
          radius: 36,
          child: Center(
            child: Container(
              key: Key('tab-$label'),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              decoration: BoxDecoration(color: selected ? AppColors.violet50 : Colors.transparent, borderRadius: BorderRadius.circular(16)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(selected ? activeIcon : icon, color: selected ? AppColors.violet : AppColors.outline, size: 24),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(fontSize: AppFont.tab, fontWeight: selected ? FontWeight.w800 : FontWeight.w700, color: selected ? AppColors.violet : AppColors.muted),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        key: shellScaffoldKey,
        drawer: const AppDrawer(),
        body: navigationShell,
        bottomNavigationBar: SafeArea(
          top: false,
          child: SizedBox(
            height: 84,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.bottomCenter,
              children: [
                Container(
                  height: 70,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border(top: BorderSide(color: AppColors.line)),
                    boxShadow: [BoxShadow(color: Color(0x0F2B1174), blurRadius: 20, offset: Offset(0, -4))],
                  ),
                  child: Row(
                    children: [
                      item(0, Icons.home_outlined, Icons.home_rounded, 'Home'),
                      item(1, Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded, 'Reviews'),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 30),
                          child: Text(
                            'Get Reviews',
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              fontSize: AppFont.tab,
                              fontWeight: current == 2 ? FontWeight.w800 : FontWeight.w700,
                              color: current == 2 ? AppColors.violet : AppColors.muted,
                            ),
                          ),
                        ),
                      ),
                      item(3, Icons.edit_note_outlined, Icons.edit_note_rounded, 'Posts'),
                      item(4, Icons.photo_library_outlined, Icons.photo_library_rounded, 'Photos'),
                    ],
                  ),
                ),
                Positioned(
                  bottom: 34,
                  child: GestureDetector(
                    onTap: () => _go(2),
                    child: Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        gradient: AppColors.brandGradient,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 4),
                        boxShadow: AppShadows.glow,
                      ),
                      child: const Icon(Icons.qr_code_2_rounded, color: Colors.white, size: 28),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
