// Desktop sidebar (>= 900 px). One row style for every item; screens grouped so
// each one is a click away. Phones keep the bottom bar in App.tsx.
import { type Route, useBusiness, useFeedback, useNotifications, useStore, useUser } from '../store';
import { supabase } from '../lib/supabase';
import { BrandMark, Icon } from '../ui';
import { UserAvatar } from '../widgets';
import '../styles.sidebar.css';

type Item = { route: Route; icon: string; label: string; badge?: 'messages' | 'notifications'; section?: string };
// Order chosen by the owner (27 Nov, CLONE_SPEC 4.1): the five tabs first, then Google, then settings.
// Notifications is kept (the owner's list leaves it out, but the bell is not on every desktop page).
const GROUPS: { title: string; items: Item[] }[] = [
  { title: 'Main', items: [
    { route: 'home', icon: 'home', label: 'Home' },
    { route: 'reviews', icon: 'chat_bubble', label: 'Reviews', badge: 'messages' },
    { route: 'get-reviews', icon: 'qr_code_2', label: 'Get Reviews' },
    { route: 'posts', icon: 'edit_note', label: 'Posts' },
    { route: 'photos', icon: 'photo_library', label: 'Photos' },
  ] },
  { title: 'Google profile', items: [
    { route: 'google', icon: 'storefront', label: 'Google profile' },
    { route: 'report', icon: 'description', label: 'Reports' },
    { route: 'stats', icon: 'insights', label: 'Google stats' },
    { route: 'keywords', icon: 'search', label: 'Keywords' },
  ] },
  { title: 'Settings', items: [
    { route: 'account', icon: 'stars', label: 'My plan', section: 'plan' },
    { route: 'account', icon: 'tune', label: 'Preferences', section: 'preferences' },
    { route: 'templates', icon: 'bookmarks', label: 'Reply templates' },
    { route: 'activity', icon: 'history', label: 'Activity log' },
    { route: 'notifications', icon: 'notifications', label: 'Notifications', badge: 'notifications' },
    { route: 'account', icon: 'person', label: 'Account' },
  ] },
];

export function Sidebar() {
  const s = useStore();
  const user = useUser();
  const b = useBusiness();
  // Badges read RevYne's own tables only (no Google API calls on every page).
  const fb = useFeedback();
  const nt = useNotifications();
  const counts = {
    messages: fb.data?.filter((f) => f.unread).length ?? 0,
    notifications: nt.data?.filter((n) => n.unread).length ?? 0,
  };

  return (
    <aside className="sidebar" aria-label="Main menu">
      <div className="sb-brand"><BrandMark size={30} /></div>
      <div className="sb-biz">
        <div className="sb-biz-name ellipsis" title={b.name}>{b.name}</div>
        <div className="sb-biz-sub">
          <span className={`sb-dot${b.isVerified ? ' on' : ''}`} />
          {b.isVerified ? 'On Google' : 'Not connected'}
        </div>
      </div>
      <nav className="sb-nav">
        {GROUPS.map((g) => (
          <div key={g.title} className="sb-group">
            <div className="sb-title">{g.title}</div>
            {g.items.map((it) => {
              // Notifications open as a slide-over panel on desktop (D1.5).
              const panel = it.route === 'notifications';
              // My plan and Preferences are sections of Account: "Account" stays off while one is open.
              const sec = s.route === 'account' ? s.query.get('section') : null;
              const inRoute = s.route === it.route && (it.section ? sec === it.section : it.route !== 'account' || (sec !== 'plan' && sec !== 'preferences' && sec !== 'review'));
              const on = panel ? s.notifOpen || s.route === 'notifications' : inRoute && !s.notifOpen;
              const n = it.badge ? counts[it.badge] : 0;
              return (
                <button
                  key={it.route + (it.section ?? '')}
                  className={`sb-item${on ? ' on' : ''}`}
                  aria-current={on && !panel ? 'page' : undefined}
                  aria-haspopup={panel ? 'dialog' : undefined}
                  onClick={() => (panel ? s.setNotifOpen(true) : it.section ? s.go(it.route, `section=${it.section}`) : s.go(it.route))}
                >
                  <Icon name={it.icon} fill={on} />
                  <span className="grow ellipsis">{it.label}</span>
                  {n > 0 && <span className="sb-badge" aria-label={`${n} new`}>{n > 99 ? '99+' : n}</span>}
                </button>
              );
            })}
          </div>
        ))}
      </nav>
      <button className="sb-foot" onClick={() => s.go('account')} aria-label="Account">
        <UserAvatar size={34} />
        <div className="grow" style={{ minWidth: 0 }}>
          <div className="sb-foot-name ellipsis">{(user.user_metadata?.full_name as string) ?? 'Your account'}</div>
          <div className="sb-foot-mail ellipsis">{user.email}</div>
        </div>
      </button>
      <button className="sb-signout" onClick={() => supabase.auth.signOut()}>
        <Icon name="logout" />
        Sign out
      </button>
    </aside>
  );
}
