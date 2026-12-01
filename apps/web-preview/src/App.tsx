import { lazy, Suspense, useCallback, useEffect, useRef, useState } from 'react';
import { NotificationsPanel } from './screens/Notifications';
import { Sidebar } from './components/Sidebar';
import { MenuDrawer, PhoneHeader } from './components/PhoneMenu';
import { BusinessContext, SessionContext, StoreProvider, TABS, useSession, useStore, type Route } from './store';
import { useQuery } from './lib/query';
import { fetchMyBusiness } from './lib/api';
import { configMissing } from './lib/supabase';
import { GradientButton, Icon, ToastContext } from './ui';
import { PageSkeleton } from './widgets';
import { HowToPlayer } from './components/HowToPlayer';
// Screens load on first use (code splitting): the first visit downloads the
// shell and the current screen only; charts, PDF and calendar code come later.
import { t, useLang } from './i18n';
const SignInScreen = lazy(() => import('./screens/SignIn'));
const OnboardingScreen = lazy(() => import('./screens/Onboarding'));
const HomeScreen = lazy(() => import('./screens/Home'));
const ReviewsScreen = lazy(() => import('./screens/Reviews'));
const GetReviewsScreen = lazy(() => import('./screens/GetReviews'));
const GoogleScreen = lazy(() => import('./screens/Google'));
const StatsScreen = lazy(() => import('./screens/Stats'));
const PostsScreen = lazy(() => import('./screens/Posts'));
const PhotosScreen = lazy(() => import('./screens/Photos'));
const KeywordsScreen = lazy(() => import('./screens/Keywords'));
const ReportScreen = lazy(() => import('./screens/Report'));
const CreatePostScreen = lazy(() => import('./screens/CreatePost'));
const AccountScreen = lazy(() => import('./screens/Account'));
const ActivityScreen = lazy(() => import('./screens/Activity'));
const NotificationsScreen = lazy(() => import('./screens/Notifications'));
const TemplatesScreen = lazy(() => import('./screens/Templates'));

// lib/features/shell/home_shell.dart — Home · Reviews · [Get Reviews] · Google · Account.
// Phone bottom bar only; the desktop menu lives in components/Sidebar.tsx.
const NAV: { route: Route; icon: string; label: string }[] = [
  { route: 'home', icon: 'home', label: 'Home' },
  { route: 'reviews', icon: 'chat_bubble', label: 'Reviews' },
  { route: 'get-reviews', icon: 'qr_code_2', label: 'Get Reviews' },
  { route: 'posts', icon: 'edit_note', label: 'Posts' },
  { route: 'photos', icon: 'photo_library', label: 'Photos' },
];

const TITLES: Record<Route, string> = {
  home: 'nav.home', reviews: 'nav.reviews', 'get-reviews': 'nav.getReviews', posts: 'nav.posts', photos: 'nav.photos', keywords: 'nav.keywords', google: 'title.manageGoogleProfile', account: 'nav.account', stats: 'nav.googleStats',
  report: 'nav.reports', 'new-post': 'title.createPost', activity: 'nav.activityLog', notifications: 'title.notifications', templates: 'nav.replyTemplates',
};

export function Shell() {
  const lang = useLang();
  const s = useStore();
  const main = useRef<HTMLElement>(null);
  const first = useRef(true);
  // Screen readers hear where they are: the tab title names the page, and focus moves to the
  // page content after a menu click (not on first load).
  useEffect(() => {
    document.title = `${t(TITLES[s.route])} · RevYne`;
    if (first.current) { first.current = false; return; }
    main.current?.focus({ preventScroll: true });
  }, [s.route, lang]);

  const screen = {
    home: <HomeScreen />,
    reviews: <ReviewsScreen />,
    'get-reviews': <GetReviewsScreen />,
    posts: <PostsScreen />,
    photos: <PhotosScreen />,
    keywords: <KeywordsScreen />,
    google: <GoogleScreen />,
    account: <AccountScreen />,
    stats: <StatsScreen />,
    report: <ReportScreen />,
    'new-post': <CreatePostScreen />,
    activity: <ActivityScreen />,
    notifications: <NotificationsScreen />,
    templates: <TemplatesScreen />,
  }[s.route];

  return (
    <div className="app">
      {/* Hash routes use "#/...", so a "#main" link would change the page; this button moves focus instead. */}
      <button className="skip-link" onClick={() => main.current?.focus()}>{t('app.skipToContent')}</button>
      <Sidebar />

      <NotificationsPanel />
      <MenuDrawer />
      <main ref={main} tabIndex={-1} key={s.route}>
        {TABS.includes(s.route) && <PhoneHeader />}
        <Suspense fallback={<PageSkeleton />}>{screen}</Suspense>
      </main>
      <HowToPlayer route={s.route} />

      {/* Tabs stay visible on pushed pages too (owner's choice, 27 Nov). The bar is phone-only (CSS). */}
      {(
        <nav className="bottom-nav" aria-label={t('app.mainTabs')}>
          <div className="bar">
            {NAV.map((n) =>
              n.route === 'get-reviews' ? (
                <button key={n.route} className={`nav-item center${s.tab === n.route ? ' on' : ''}`} aria-current={s.tab === n.route ? 'page' : undefined} onClick={() => s.go(n.route)}>
                  {n.label}
                </button>
              ) : (
                <button key={n.route} className={`nav-item${s.tab === n.route ? ' on' : ''}`} aria-current={s.tab === n.route ? 'page' : undefined} onClick={() => s.go(n.route)}>
                  <Icon name={n.icon} fill={s.tab === n.route} />
                  {n.label}
                </button>
              ),
            )}
          </div>
          <button className="fab" aria-label={t('nav.getReviews')} onClick={() => s.go('get-reviews')}>
            <Icon name="qr_code_2" />
          </button>
        </nav>
      )}
    </div>
  );
}

/** Splash while the account loads (router.dart _LoadingScreen). */
export function Splash() {
  return (
    <div style={{ minHeight: '100vh', background: 'var(--gradient)', display: 'grid', placeItems: 'center', color: '#fff' }}>
      <div className="col" style={{ alignItems: 'center' }}>
        <img src="/logo.png" alt="" width={104} height={104} style={{ borderRadius: 28 }} />
        <div style={{ fontSize: 28, fontWeight: 800, letterSpacing: -0.4, marginTop: 16 }}>RevYne</div>
        <span className="spinner" style={{ width: 24, height: 24, marginTop: 32 }} />
      </div>
    </div>
  );
}

/** Gate (router.dart): signed out → sign-in; business unknown → loading/error; none → onboarding. */
function Gate() {
  const session = useSession();
  const business = useQuery(session ? `business:${session.user.id}` : null, fetchMyBusiness);

  if (configMissing) {
    return (
      <div className="page narrow" style={{ paddingTop: 80 }}>
        <h1 className="h-small">Missing configuration</h1>
        <p className="muted">Create apps/web-preview/.env.local from .env.example (Supabase URL and publishable key), then restart the dev server.</p>
      </div>
    );
  }
  if (session === undefined) return <Splash />;
  if (!session) return <Suspense fallback={<Splash />}><SignInScreen /></Suspense>;

  return (
    <SessionContext.Provider value={session}>
      {business.data === undefined && business.error ? (
        <div className="page narrow" style={{ paddingTop: 80, textAlign: 'center' }}>
          <Icon name="cloud_off" size={48} color="var(--outline)" />
          <h2 style={{ fontSize: 18, fontWeight: 700 }}>{t('app.loadError.title')}</h2>
          <p className="muted">{t('app.loadError.body')}</p>
          <div style={{ maxWidth: 240, margin: '0 auto' }}><GradientButton label={t('common.tryAgain')} onClick={business.reload} /></div>
        </div>
      ) : business.data === undefined ? (
        <Splash />
      ) : business.data === null ? (
        <Suspense fallback={<Splash />}><OnboardingScreen onDone={business.reload} /></Suspense>
      ) : (
        <BusinessContext.Provider value={business.data}>
          <Shell />
        </BusinessContext.Provider>
      )}
    </SessionContext.Provider>
  );
}

export default function App() {
  const [toast, setToast] = useState<string | null>(null);
  const timer = useRef<number>();
  const show = useCallback((m: string) => {
    setToast(m);
    window.clearTimeout(timer.current);
    timer.current = window.setTimeout(() => setToast(null), 3200);
  }, []);
  return (
    <StoreProvider>
      <ToastContext.Provider value={show}>
        <Gate />
        {toast && <div className="toast" key={toast}>{toast}</div>}
      </ToastContext.Provider>
    </StoreProvider>
  );
}

