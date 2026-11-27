// Desktop sidebar (>= 900 px). One row style for every item; screens grouped so
// each one is a click away. Phones keep the bottom bar in App.tsx.
import { type Route, useBusiness, useFeedback, useNotifications, useStore, useUser } from '../store';
import { BrandMark, Icon } from '../ui';
import { UserAvatar } from '../widgets';
import '../styles.sidebar.css';

type Item = { route: Route; icon: string; label: string; badge?: 'messages' | 'notifications'; section?: string };
const GROUPS: { title: string; items: Item[] }[] = [
  { title: 'Overview', items: [
    { route: 'home', icon: 'home', label: 'Home' },
    { route: 'notifications', icon: 'notifications', label: 'Notifications', badge: 'notifications' },
  ] },
  { title: 'Customers', items: [
    { route: 'reviews', icon: 'chat_bubble', label: 'Reviews', badge: 'messages' },
    { route: 'get-reviews', icon: 'qr_code_2', label: 'Get Reviews' },
  ] },
  { title: 'Google profile', items: [
    { route: 'google', icon: 'storefront', label: 'Profile & posts' },
    { route: 'new-post', icon: 'edit_note', label: 'Create post' },
    { route: 'stats', icon: 'insights', label: 'Google stats' },
  ] },
  { title: 'Reports', items: [
    { route: 'report', icon: 'description', label: 'Monthly report' },
    { route: 'activity', icon: 'history', label: 'Activity log' },
  ] },
  { title: 'Settings', items: [
    { route: 'templates', icon: 'bookmarks', label: 'Reply templates' },
    { route: 'account', icon: 'person', label: 'Account' },
    { route: 'account', icon: 'stars', label: 'Plan & billing', section: 'plan' },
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
              // Plan & billing is a section of Account: "Account" stays off while it is open.
              const onPlan = s.route === 'account' && s.query.get('section') === 'plan';
              const inRoute = s.route === it.route && (it.section ? onPlan : it.route !== 'account' || !onPlan);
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
      <button className="sb-foot" onClick={() => s.go('account')}>
        <UserAvatar size={34} />
        <div className="grow" style={{ minWidth: 0 }}>
          <div className="sb-foot-name ellipsis">{(user.user_metadata?.full_name as string) ?? 'Your account'}</div>
          <div className="sb-foot-mail ellipsis">{user.email}</div>
        </div>
      </button>
    </aside>
  );
}
