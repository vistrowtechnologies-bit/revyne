// Shown instead of the web app on a phone: RevYne's web version is for computers; phones use the Android app.
import { ANDROID_APP_URL, CONTACT_EMAIL } from '../lib/appLinks';
import { BrandMark } from '../ui';
import '../styles.css';
import './kit/kit.css';

export default function PhoneNotice() {
  const href = ANDROID_APP_URL || `mailto:${CONTACT_EMAIL}?subject=${encodeURIComponent('RevYne Android app')}`;
  return (
    <main className="phone-notice" tabIndex={-1}>
      <div className="pn-card">
        <BrandMark size={40} />
        <h1 className="h-medium" style={{ marginTop: 20 }}>RevYne is better in the app</h1>
        <p className="muted" style={{ fontSize: 'var(--fs-card-title)', lineHeight: 1.5, marginTop: 10 }}>
          This website is made for computers. On your phone, use the RevYne Android app: it has everything, built for your phone.
        </p>
        <a className="btn-primary" href={href} {...(ANDROID_APP_URL ? { target: '_blank', rel: 'noopener noreferrer' } : {})} style={{ marginTop: 24, width: '100%', justifyContent: 'center' }}>
          {ANDROID_APP_URL ? 'Get the Android app' : 'Get early access'}
        </a>
        {!ANDROID_APP_URL && <p className="muted" style={{ fontSize: 'var(--fs-chip)', marginTop: 10 }}>The app is not on Google Play yet. This opens an email to {CONTACT_EMAIL}.</p>}
        <p className="muted" style={{ fontSize: 'var(--fs-body)', lineHeight: 1.5, marginTop: 20 }}>
          On a laptop or desktop? Open this page there to use the full dashboard.
        </p>
      </div>
    </main>
  );
}
