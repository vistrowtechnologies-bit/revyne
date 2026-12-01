// Google access can expire (backend status "reconnect"). This is the one way back: the existing connect popup, then every
// Google-backed screen reloads. Used by the Home card and the Google Profile page error.
import { useState } from 'react';
import { connectGoogleProfile, GoogleCancelled } from '../lib/google';
import { BlockedError } from '../lib/api';
import { invalidate } from '../lib/query';
import { Card, Icon, useToast } from '../ui';
import { t, useLang } from '../i18n';

export const isReconnect = (e?: Error | null) => e instanceof BlockedError && e.block === 'reconnect';

export function useReconnect() {
  const toast = useToast();
  const [busy, setBusy] = useState(false);
  const run = async () => {
    setBusy(true);
    let message = '';
    try {
      const r = await connectGoogleProfile();
      if (r.status === 'ok') {
        message = t('reconnect.done');
        await invalidate('business', 'dashboard', 'insights', 'profile', 'greviews', 'photos', 'posts', 'keyword-gaps', 'report');
      } else if (r.status === 'missing_scope') message = t('google.toast.missingScope');
      else if (r.status === 'api_not_approved') message = t('reconnect.notApproved');
      else message = t('reconnect.failed');
    } catch (e) {
      if (!(e instanceof GoogleCancelled)) message = (e as Error).message || t('reconnect.failed');
    }
    setBusy(false);
    if (message) toast(message);
  };
  return { busy, run };
}

export function ReconnectButton({ className = 'btn-primary' }: { className?: string }) {
  useLang();
  const { busy, run } = useReconnect();
  return (
    <button className={className} disabled={busy} onClick={run}>
      {busy ? <span className="spinner" style={{ width: 18, height: 18, borderWidth: 2 }} /> : <Icon name="link" />}{t('reviews.err.reconnect.title')}
    </button>
  );
}

/** Home: a calm amber card. Says plainly that the dashes are missing data, not zeros. */
export function ReconnectCard() {
  useLang();
  return (
    <Card pad={16} className="reconnect-card">
      <div className="row" style={{ gap: 12, alignItems: 'flex-start' }}>
        <Icon name="link_off" color="var(--amber-ink)" />
        <div className="grow">
          <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{t('reconnect.cardTitle')}</div>
          <div style={{ fontSize: 'var(--fs-body)', marginTop: 4, color: 'var(--ink)' }}>
            {t('reconnect.cardBody')}
          </div>
          <div style={{ marginTop: 12 }}><ReconnectButton /></div>
        </div>
      </div>
    </Card>
  );
}
