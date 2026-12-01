// Desktop sidebar (>= 900 px). One row style for every item; screens grouped so
// each one is a click away. Phones keep the bottom bar in App.tsx.
import { type Route, useBusiness, useFeedback, useNotifications, useStore, useUser } from '../store';
import { supabase } from '../lib/supabase';
import { t, useLang } from '../i18n';
import { BrandMark, Icon } from '../ui';
import { NotificationBell, UserAvatar } from '../widgets';
import '../styles.sidebar.css';

type Item = { route: Route; icon: string; label: string; badge?: 'messages' | 'notifications'; section?: string };
// Order chosen by the owner (27 Nov, CLONE_SPEC 4.1): the five tabs first, then Google, then settings.
// Notifications is not a menu item (owner's list, 28 Nov): the bell next to the logo opens the same panel on every page.
const GROUPS: { title: string; items: Item[] }[] = [
  { title: 'nav.group.main', items: [
    { route: 'home', icon: 'home', label: 'nav.home' },
    { route: 'reviews', icon: 'chat_bubble', label: 'nav.reviews', badge: 'messages' },
    { route: 'get-reviews', icon: 'qr_code_2', label: 'nav.getReviews' },
    { route: 'posts', icon: 'edit_note', label: 'nav.posts' },
    { route: 'photos', icon: 'photo_library', label: 'nav.photos' },
  ] },
  { title: 'nav.group.googleProfile', items: [
    { route: 'google', icon: 'storefront', label: 'nav.googleProfile' },
    { route: 'report', icon: 'description', label: 'nav.reports' },
    { route: 'stats', icon: 'insights', label: 'nav.googleStats' },
    { route: 'keywords', icon: 'search', label: 'nav.keywords' },
  ] },
  { title: 'nav.group.settings', items: [
    { route: 'account', icon: 'stars', label: 'nav.myPlan', section: 'plan' },
    { route: 'account', icon: 'tune', label: 'nav.preferences', section: 'preferences' },
    { route: 'templates', icon: 'bookmarks', label: 'nav.replyTemplates' },
    { route: 'activity', icon: 'history', label: 'nav.activityLog' },
    { route: 'account', icon: 'person', label: 'nav.account' },
  ] },
];

export function Sidebar() {
  useLang();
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
    <aside className="sidebar" aria-label={t('app.mainMenu')}>
      <div className="sb-brand row"><BrandMark size={30} /><div className="grow" /><NotificationBell /></div>
      <div className="sb-biz">
        <div className="sb-biz-name ellipsis" title={b.name}>{b.name}</div>
        <div className="sb-biz-sub">
          <span className={`sb-dot${b.isVerified ? ' on' : ''}`} />
          {b.isVerified ? t('nav.onGoogle') : t('nav.notConnected')}
        </div>
      </div>
      <nav className="sb-nav">
        {GROUPS.map((g) => (
          <div key={g.title} className="sb-group">
            <div className="sb-title">{t(g.title)}</div>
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
                  <span className="grow ellipsis">{t(it.label)}</span>
                  {n > 0 && <span className="sb-badge" aria-label={t('nav.newBadge', { n })}>{n > 99 ? '99+' : n}</span>}
                </button>
              );
            })}
          </div>
        ))}
      </nav>
      <button className="sb-foot" onClick={() => s.go('account')} aria-label={t('nav.account')}>
        <UserAvatar size={34} />
        <div className="grow" style={{ minWidth: 0 }}>
          <div className="sb-foot-name ellipsis">{(user.user_metadata?.full_name as string) ?? t('nav.yourAccount')}</div>
          <div className="sb-foot-mail ellipsis">{user.email}</div>
        </div>
      </button>
      <button className="sb-signout" onClick={() => supabase.auth.signOut()}>
        <Icon name="logout" />
        {t('nav.signOut')}
      </button>
    </aside>
  );
}
