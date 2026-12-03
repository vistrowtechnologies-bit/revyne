import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';
import 'app_drawer.dart';

/// The shell's Scaffold, which owns the side menu. Home has a Scaffold of its own,
/// so its menu button must open the drawer through this key.
final shellScaffoldKey = GlobalKey<ScaffoldState>();

void Function(Widget page)? _pushInShell;
void Function()? _popTabToRoot;
String? Function()? _topPageName;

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

/// Closes every page pushed on top of the current tab, back to the tab's own
/// first page. No-op when no shell is mounted.
void popTabToRoot() => _popTabToRoot?.call();

/// The runtime type name of the page [pushInShell] put on top of the current
/// tab, or null when the tab shows its own first page.
String? topShellPageName() => _topPageName?.call();

/// Space above the bottom bar that the raised Get Reviews circle overhangs.
/// The shell reserves it so no page content sits under the circle.
const double shellBarHeight = 70;
const double shellCircleSize = 60;
const double shellCircleBottom = 34;
const double shellBarReserve = shellCircleBottom + shellCircleSize; // total bar region height, circle top included

/// Bottom navigation: Home · Reviews · [Get Reviews] · Google · Account.
/// Get Reviews is the raised gradient button — the app's main action.
///
/// Android Back: returns to the previously visited tab, then to Home, and on
/// Home needs a second press to exit. (Tabs keep no route history of their
/// own, so without this Back closed the app from any tab.) Sheets and pushed
/// screens sit above the shell and still close first.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  final List<int> _history = [];
  DateTime? _lastBackOnHome;
  bool _movingBack = false;

  StatefulNavigationShell get _shell => widget.navigationShell;

  /// The current tab's own navigator, where pushed pages live.
  NavigatorState? get _tabNavigator => _shell.route.branches[_shell.currentIndex].navigatorKey.currentState;

  @override
  void initState() {
    super.initState();
    _pushInShell = (page) => _tabNavigator?.push(MaterialPageRoute(settings: RouteSettings(name: page.runtimeType.toString()), builder: (_) => page));
    _popTabToRoot = () => _tabNavigator?.popUntil((r) => r.isFirst || r.settings is Page); // only imperatively pushed pages; go_router's own pages stay
    _topPageName = () {
      String? name;
      _tabNavigator?.popUntil((r) {
        name = (r.isFirst || r.settings is Page) ? null : r.settings.name;
        return true; // only peeks, pops nothing
      });
      return name;
    };
  }

  @override
  void didUpdateWidget(HomeShell old) {
    super.didUpdateWidget(old);
    // Every tab change counts (cards, avatar, drawer and to-do use context.go, not the tab bar).
    final from = old.navigationShell.currentIndex;
    final to = widget.navigationShell.currentIndex;
    if (from == to) return;
    // Home is the top level: arriving on it starts a fresh history, so Back from Home
    // goes straight to the exit prompt instead of walking through tabs seen before.
    // A Home sub page (Account, Google Profile: '/home/...') is not that: Back from it
    // must still return to the tab it was opened from.
    if (to == 0 && !GoRouter.of(context).routerDelegate.currentConfiguration.uri.path.startsWith('/home/')) {
      _history.clear();
      _movingBack = false;
      return;
    }
    if (_movingBack) {
      _movingBack = false;
      return;
    }
    _history
      ..remove(to)
      ..remove(from)
      ..add(from);
    if (_history.length > 8) _history.removeAt(0);
  }

  @override
  void dispose() {
    _pushInShell = null;
    _popTabToRoot = null;
    _topPageName = null;
    super.dispose();
  }

  /// Closes the imperatively pushed pages (menu pages) of one tab's navigator.
  void _popPushed(int branch) {
    _shell.route.branches[branch].navigatorKey.currentState?.popUntil((r) => r.isFirst || r.settings is Page);
  }

  /// A bottom tab tap, from any page: closes every pushed page (on the current
  /// tab and on the target) and shows the target tab's first page, even when
  /// that tab is already selected or shows a sub page (Account, Preferences).
  void _go(int index) {
    _popPushed(_shell.currentIndex);
    _popPushed(index);
    // Tapping a tab means "start of that tab": nothing visited before is kept for Back.
    _history.remove(index);
    _shell.goBranch(index, initialLocation: true);
    setState(() {});
  }

  /// Closes an open side menu. True when it was open (Back is then used up).
  bool _closeDrawerIfOpen() {
    final scaffold = shellScaffoldKey.currentState;
    if (scaffold != null && scaffold.isDrawerOpen) {
      scaffold.closeDrawer();
      return true;
    }
    return false;
  }

  void _onBack() {
    // An open side menu closes first, then a page on top of the tab, then tabs change.
    if (_closeDrawerIfOpen()) return;
    // A page opened on top of this tab closes first; only then does Back change tabs.
    final tab = _tabNavigator;
    if (tab != null && tab.canPop()) {
      tab.pop();
      // go_router updates its address after the pop; look again once it has, or the
      // tab bar keeps showing "no tab lit" (a sub page) on the page we returned to.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
      return;
    }
    // History is cleared whenever Home's own first page is reached, so on Home it only
    // holds the tab an open sub page (Account) came from.
    if (_history.isNotEmpty) {
      _movingBack = true;
      final target = _history.removeLast();
      _popPushed(_shell.currentIndex);
      // Home always shows its first page: a sub page (Account) left earlier is not revived.
      _shell.goBranch(target, initialLocation: target == 0);
      setState(() {});
      return;
    }
    if (_shell.currentIndex != 0) {
      _movingBack = true;
      // Home's own first page: its branch may still hold a sub page (Account)
      // the owner already left with Back.
      _popPushed(0);
      _shell.goBranch(0, initialLocation: true);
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
      ..showSnackBar(SnackBar(content: Text(tr(ref, 'common.exitHint')), duration: const Duration(seconds: 2)));
  }

  /// Desktop / wide browser: left sidebar + centred content column.
  Widget _wide(BuildContext context, bool subPage) {
    final current = subPage ? -1 : _shell.currentIndex;
    Widget nav(int index, IconData icon, IconData activeIcon, String label) {
      label = trWatch(ref, label);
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

    Widget link(IconData icon, String labelKey, String route) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => context.go(route),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(children: [
                Icon(icon, color: AppColors.muted, size: 22),
                const SizedBox(width: 14),
                Text(trWatch(ref, labelKey), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.cardTitle, color: AppColors.ink)),
              ]),
            ),
          ),
        );

    return Scaffold(
      key: shellScaffoldKey,
      drawer: const AppDrawer(),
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
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          const Icon(Icons.qr_code_2_rounded, color: Colors.white, size: 20),
                          const SizedBox(width: 8),
                          Flexible(child: Text(trWatch(ref, 'nav.getReviews'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle))),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
              nav(0, Icons.home_outlined, Icons.home_rounded, 'nav.home'),
              nav(1, Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded, 'nav.reviews'),
              nav(3, Icons.edit_note_outlined, Icons.edit_note_rounded, 'nav.posts'),
              nav(4, Icons.photo_library_outlined, Icons.photo_library_rounded, 'nav.photos'),
              link(Icons.storefront_outlined, 'nav.googleProfileShort', Routes.google),
              link(Icons.person_outline_rounded, 'nav.account', Routes.account),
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
    // The delegate's own configuration, not routeInformationProvider: a pop of a
    // go_router page updates the delegate at once, the provider's value later.
    final uri = GoRouter.of(context).routerDelegate.currentConfiguration.uri;
    return uri.path.startsWith('/home/');
  }

  /// Back closes an open side menu before anything else, even when a pushed
  /// page sits in the tab navigator (go_router would pop that page first), then
  /// follows [_onBack].
  Widget _withBack(Widget child) => BackButtonListener(
        onBackButtonPressed: () async => _closeDrawerIfOpen(),
        child: PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _onBack();
          },
          child: child,
        ),
      );

  @override
  Widget build(BuildContext context) {
    // Rebuild whenever the route changes so the highlight follows the location.
    return ListenableBuilder(
      listenable: Listenable.merge([GoRouter.of(context).routeInformationProvider, GoRouter.of(context).routerDelegate]),
      builder: (context, _) => _buildShell(context),
    );
  }

  Widget _buildShell(BuildContext context) {
    final subPage = _onSubPage(context);
    // Same drawer, key and Back handling on every screen size.
    if (MediaQuery.sizeOf(context).width >= 900) return _withBack(_wide(context, subPage));
    final current = subPage ? -1 : _shell.currentIndex;
    final navigationShell = _shell;

    Widget item(int index, IconData icon, IconData activeIcon, String label) {
      // [label] is the English name (it keys the tab for tests); the shown text is translated.
      final shown = trWatch(ref, 'nav.${label == 'Get Reviews' ? 'getReviews' : label.toLowerCase()}');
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
                    shown,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: AppFont.tab, fontWeight: selected ? FontWeight.w800 : FontWeight.w700, color: selected ? AppColors.violet : AppColors.muted),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return _withBack(
      Scaffold(
        key: shellScaffoldKey,
        drawer: const AppDrawer(),
        body: navigationShell,
        bottomNavigationBar: SafeArea(
          top: false,
          child: SizedBox(
            height: shellBarReserve,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.bottomCenter,
              children: [
                Container(
                  height: shellBarHeight,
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
                            trWatch(ref, 'nav.getReviews'),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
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
                  bottom: shellCircleBottom,
                  child: GestureDetector(
                    onTap: () => _go(2),
                    child: Container(
                      width: shellCircleSize,
                      height: shellCircleSize,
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
