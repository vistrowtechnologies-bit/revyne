// lib/features/onboarding/* — connect Google Business Profile → choose location
// → products, tone and languages → QR ready.
import { useState } from 'react';
import { QRCodeSVG } from 'qrcode.react';
import { supabase, reviewLink } from '../lib/supabase';
import * as api from '../lib/api';
import { connectGoogleProfile, GoogleCancelled } from '../lib/google';
import { openWhatsApp, reviewRequestMessage } from '../lib/options';
import { Card, Gap, GradientButton, Icon, useToast } from '../ui';
import { usePalette } from '../store';
import { t, useLang } from '../i18n';
import { Preferences } from '../components/Preferences';
import StatusMark from '../components/reactbits/StatusMark';
import ShinyText from '../components/reactbits/ShinyText';

type Step = 'connect' | 'choose' | 'preferences' | 'done';
const STEPS: Step[] = ['connect', 'choose', 'preferences', 'done'];

export default function OnboardingScreen({ onDone }: { onDone: () => void }) {
  useLang();
  const [step, setStep] = useState<Step>('connect');
  const [busy, setBusy] = useState(false);
  const [status, setStatus] = useState<api.ConnectStatus | null>(null);
  const [locations, setLocations] = useState<api.LocationOption[]>([]);
  const [claiming, setClaiming] = useState<string | null>(null);
  const [business, setBusiness] = useState<api.Business | null>(null);
  const [products, setProducts] = useState<string[]>([]);
  const [tone, setTone] = useState('friendly');
  const [languages, setLanguages] = useState<string[]>(['en', 'hi']);
  const [error, setError] = useState<string | null>(null);
  const pal = usePalette();

  const apply = (r: api.ConnectResult) => {
    if (r.status === 'already_has_business') {
      setBusy(false);
      onDone(); // finished elsewhere — open the app
      return;
    }
    const has = r.status === 'ok' && r.locations.length > 0;
    setBusy(false);
    setStatus(r.status);
    setLocations(r.locations);
    setStep(has ? 'choose' : 'connect');
  };

  const run = async (call: () => Promise<api.ConnectResult>) => {
    if (busy) return;
    setBusy(true);
    setError(null);
    setStatus(null);
    try {
      apply(await call());
    } catch (e) {
      setBusy(false);
      if (!(e instanceof GoogleCancelled)) setError((e as Error).message || t('onb.connectFailed'));
    }
  };

  const claim = async (o: api.LocationOption) => {
    if (claiming || o.takenByOther) return;
    setClaiming(o.location);
    setError(null);
    try {
      const r = await api.claimLocation(o);
      if (r.status === 'ok' && r.business) {
        setBusiness(r.business);
        setProducts(r.business.products);
        setTone(r.business.replyTone);
        setLanguages(r.business.reviewLanguages);
        setStep('preferences');
      } else if (r.status === 'already_has_business') onDone();
      else if (r.status === 'location_taken') setError(t('onb.locationTaken'));
      else if (r.status === 'api_not_approved' || r.status === 'reconnect') {
        setStatus(r.status);
        setStep('connect');
      } else setError(t('onb.notManager'));
    } catch (e) {
      setError((e as Error).message || t('onb.claimFailed'));
    } finally {
      setClaiming(null);
    }
  };

  const save = async () => {
    if (!business || busy) return;
    setBusy(true);
    setError(null);
    try {
      setBusiness(await api.updatePreferences(business.id, { products, reviewLanguages: languages, replyTone: tone }));
      setStep('done');
    } catch {
      setError(t('onb.saveFailed'));
    } finally {
      setBusy(false);
    }
  };

  return (
    <div style={{ minHeight: '100vh' }}>
      <header className="appbar" style={{ maxWidth: 640 }}>
        {step === 'choose' && <button className="ibtn" aria-label={t('common.back')} onClick={() => setStep('connect')}><Icon name="arrow_back" /></button>}
        <h1 style={{ paddingLeft: 8 }}>{t('onb.title')}</h1>
        {step !== 'done' && <button className="ibtn" title={t('nav.signOut')} onClick={() => supabase.auth.signOut()}><Icon name="logout" /></button>}
      </header>
      <div className="page pushed" style={{ maxWidth: 640 }}>
        <div className="row" style={{ gap: 6 }}>
          {STEPS.map((s, i) => (
            <div key={s} style={{ flex: 1, height: 5, borderRadius: 999, background: i <= STEPS.indexOf(step) ? 'var(--gradient)' : 'var(--violet100)' }} />
          ))}
        </div>
        <Gap h={24} />
        {step === 'connect' && <ConnectStep busy={busy} status={status} error={error} onConnect={() => run(connectGoogleProfile)} onRetry={() => run(api.gbpLocations)} />}
        {step === 'choose' && (
          <>
            <h2 className="h-small">{t('onb.choose.title')}</h2>
            <div className="muted" style={{ marginTop: 4 }}>{t('onb.choose.sub')}</div>
            <Gap h={16} />
            <div className="col" style={{ gap: 8 }}>
              {locations.map((l) => (
                <Card key={l.location} pad={16} onClick={l.takenByOther || claiming ? undefined : () => claim(l)} style={{ opacity: l.takenByOther ? 0.6 : 1 }}>
                  <div className="row" style={{ gap: 16 }}>
                    <Icon name="storefront" fill color="var(--violet)" />
                    <div className="grow">
                      <div style={{ fontWeight: 600 }}>{l.title || t('google.choose.unnamed')}</div>
                      <div className="muted" style={{ fontSize: 'var(--fs-body)' }}>{l.takenByOther ? t('onb.choose.taken') : l.city ?? ''}</div>
                    </div>
                    {claiming === l.location ? <span className="spinner" style={{ color: 'var(--violet)' }} /> : <Icon name="chevron_right" />}
                  </div>
                </Card>
              ))}
            </div>
            {error && <p style={{ color: 'var(--danger)' }}>{error}</p>}
            <div style={{ textAlign: 'center', marginTop: 8 }}>
              <button className="tbtn" onClick={() => setStep('connect')}>{t('onb.choose.otherAccount')}</button>
            </div>
          </>
        )}
        {step === 'preferences' && (
          <Preferences
            products={products}
            setProducts={setProducts}
            tone={tone}
            setTone={setTone}
            languages={languages}
            setLanguages={setLanguages}
            error={error}
            busy={busy}
            onSave={save}
          />
        )}
        {step === 'done' && business && (
          <>
            <StatusMark status="done" size={44} strokeWidth={2.4} color={pal.primary} doneColor={pal.primary} fillOpacity={0.1} label="" />
            <h2 className="h-small" style={{ marginTop: 8 }}>
              {business.name} <ShinyText text={t('onb.done.connected')} color={pal.primary} shineColor={pal.shade200} speed={2.4} />
            </h2>
            <div className="muted" style={{ marginTop: 4 }}>{t('onb.done.qr')}</div>
            <Gap h={16} />
            <ReviewLinkCard business={business} />
            <Gap h={24} />
            <GradientButton label={t('onb.done.dashboard')} onClick={onDone} />
          </>
        )}
      </div>
    </div>
  );
}

function ConnectStep({ busy, status, error, onConnect, onRetry }: { busy: boolean; status: api.ConnectStatus | null; error: string | null; onConnect: () => void; onRetry: () => void }) {
  useLang();
  const access: [string, string][] = [
    ['reviews', t('onb.access.reviews')],
    ['reply', t('onb.access.reply')],
    ['photo_library', t('onb.access.posts')],
    ['insights', t('onb.access.insights')],
  ];
  const notice: [string, string, string] | null =
    status === 'api_not_approved'
      ? ['hourglass_top', t('onb.notice.pending.title'), t('onb.notice.pending.body')]
      : status === 'ok'
        ? ['search_off', t('onb.notice.none.title'), t('onb.notice.none.body')]
        : status === 'missing_scope'
          ? ['lock', t('onb.notice.scope.title'), t('onb.notice.scope.body')]
          : status === 'no_refresh_token'
            ? ['refresh', t('onb.notice.token.title'), t('onb.notice.token.body')]
            : status === 'reconnect'
              ? ['link_off', t('onb.notice.reconnect.title'), t('onb.notice.reconnect.body')]
              : null;
  return (
    <>
      <h2 className="h-small">{t('onb.connect.title')}</h2>
      <div className="muted" style={{ marginTop: 4 }}>{t('onb.connect.sub')}</div>
      <Gap h={16} />
      <Card>
        <div style={{ fontWeight: 700, marginBottom: 8 }}>{t('onb.connect.willBeAble')}</div>
        {access.map(([icon, text]) => (
          <div key={icon} className="row" style={{ gap: 12, marginBottom: 8 }}>
            <Icon name={icon} fill size={20} color="var(--violet)" />
            <span>{text}</span>
          </div>
        ))}
        <div className="muted" style={{ fontSize: 'var(--fs-chip)', marginTop: 4 }}>{t('onb.connect.note')}</div>
      </Card>
      {notice && (
        <>
          <Gap h={16} />
          <Card pad={16} style={{ background: 'var(--amber-soft)', boxShadow: 'none' }}>
            <div className="row" style={{ gap: 12, alignItems: 'flex-start' }}>
              <Icon name={notice[0]} />
              <div>
                <div style={{ fontWeight: 700 }}>{notice[1]}</div>
                <div style={{ fontSize: 'var(--fs-chip)', marginTop: 2 }}>{notice[2]}</div>
              </div>
            </div>
          </Card>
        </>
      )}
      {error && <p style={{ color: 'var(--danger)' }}>{error}</p>}
      <Gap h={24} />
      <GradientButton label={status == null ? t('onb.connect.button') : t('onb.connect.different')} icon="storefront" busy={busy} onClick={onConnect} />
      {status === 'api_not_approved' && (
        <>
          <Gap h={8} />
          <button className="obtn" disabled={busy} onClick={onRetry}>{t('onb.checkAgain')}</button>
        </>
      )}
    </>
  );
}

/** QR code + link for the review page, with copy and WhatsApp (review_link_card.dart). */
function ReviewLinkCard({ business }: { business: api.Business }) {
  useLang();
  const toast = useToast();
  const link = reviewLink(business.publicSlug);
  return (
    <Card style={{ textAlign: 'center' }}>
      <div style={{ display: 'flex', justifyContent: 'center' }}><QRCodeSVG value={link} size={200} /></div>
      <div className="muted" style={{ fontSize: 'var(--fs-chip)', marginTop: 8, userSelect: 'all' }}>{link}</div>
      <Gap h={16} />
      <div className="row" style={{ gap: 12 }}>
        <button className="obtn" style={{ flex: 1 }} onClick={() => { navigator.clipboard?.writeText(link); toast(t('onb.linkCopied')); }}><Icon name="content_copy" />{t('onb.copy')}</button>
        <div style={{ flex: 1 }}><GradientButton label="WhatsApp" icon="share" onClick={() => openWhatsApp(reviewRequestMessage(business.name, link))} /></div>
      </div>
    </Card>
  );
}
