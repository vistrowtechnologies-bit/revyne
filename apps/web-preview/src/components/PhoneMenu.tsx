// Phone header and side menu (navigation decision, 27 Nov; CLONE_SPEC 4.1).
// Phones (< 900 px): every tab shows menu, RevYne mark, bell and profile photo; the menu lists what
// moved out of the tabs. Desktop keeps the sidebar (components/Sidebar.tsx) and never shows these.
import { Dialog, Heading, Modal, ModalOverlay } from 'react-aria-components';
import { useBusiness, useStore, useUser } from '../store';
import { supabase } from '../lib/supabase';
import { BrandMark, Icon } from '../ui';
import { NotificationBell, UserAvatar } from '../widgets';
import '../styles.nav.css';

type Entry = { icon: string; label: string; route: string; query?: string };
export const MENU: Entry[] = [
  { icon: 'storefront', label: 'Manage Google Profile', route: 'google' },
  { icon: 'description', label: 'Reports', route: 'report' },
  { icon: 'insights', label: 'Google stats', route: 'stats' },
  { icon: 'search', label: 'Keywords', route: 'keywords' },
  { icon: 'stars', label: 'My plan', route: 'account', query: 'section=plan' },
  { icon: 'tune', label: 'Preferences', route: 'account', query: 'section=preferences' },
  { icon: 'bookmarks', label: 'Reply templates', route: 'templates' },
  { icon: 'history', label: 'Activity log', route: 'activity' },
  { icon: 'person', label: 'Account', route: 'account' },
];

/** Header shown on the five tabs, phones only. */
export function PhoneHeader() {
  const s = useStore();
  return (
    <header className="phone-header">
      <button className="ibtn" aria-label="Open menu" aria-haspopup="dialog" onClick={() => s.setMenuOpen(true)}><Icon name="list" /></button>{/* the hamburger icon is not in the icon font yet (adding it needs a font download), so a list icon stands in */}
      <BrandMark />
      <div className="grow" />
      <NotificationBell />
      <button className="ph-avatar" onClick={() => s.go('account')} aria-label="Account"><UserAvatar size={36} /></button>
    </header>
  );
}

export function MenuDrawer() {
  const s = useStore();
  const b = useBusiness();
  const user = useUser();
  const go = (e: Entry) => {
    s.setMenuOpen(false);
    s.go(e.route, e.query);
  };
  return (
    <ModalOverlay className="scrim menu-scrim" isOpen={s.menuOpen} isDismissable onOpenChange={(o) => !o && s.setMenuOpen(false)}>
      <Modal className="menu-modal">
        <Dialog className="menu-panel" aria-label="Menu">
          <div className="menu-head">
            <UserAvatar size={44} />
            <div className="grow" style={{ minWidth: 0 }}>
              <Heading slot="title" className="menu-biz ellipsis">{b.name}</Heading>
              <div className="menu-sub ellipsis">{(user.user_metadata?.full_name as string) ?? user.email}</div>
            </div>
            <button className="ibtn" aria-label="Close menu" onClick={() => s.setMenuOpen(false)}><Icon name="close" color="var(--muted)" /></button>
          </div>
          <nav className="menu-list" aria-label="More">
            {MENU.map((e) => (
              <button key={e.label} className="menu-item" onClick={() => go(e)}>
                <Icon name={e.icon} />
                <span className="grow">{e.label}</span>
                <Icon name="chevron_right" color="var(--outline)" />
              </button>
            ))}
          </nav>
          <button className="menu-item menu-out" onClick={() => supabase.auth.signOut()}>
            <Icon name="logout" />
            <span className="grow">Sign out</span>
          </button>
        </Dialog>
      </Modal>
    </ModalOverlay>
  );
}
