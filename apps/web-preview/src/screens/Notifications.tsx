// lib/features/notifications/notifications_screen.dart — the in-app list (no push on the web).
import { useNotifications, useStore } from '../store';
import { invalidate } from '../lib/query';
import * as api from '../lib/api';
import { timeAgo } from '../lib/format';
import { t, useLang } from '../i18n';
import { Card, EmptyState, Gap, Icon, IconTile } from '../ui';
import { Dialog, Heading, Modal, ModalOverlay } from 'react-aria-components';
import '../styles.notifications.css';
import { ListSkeleton, LoadError } from '../widgets';
import { AppBar } from './AppBar';

function MarkAllRead() {
  useLang();
  const q = useNotifications();
  const unread = q.data?.filter((n) => n.unread).length ?? 0;
  if (!unread) return null;
  return (
    <button
      className="tbtn"
      onClick={async () => {
        await api.markAllNotificationsRead().catch(() => {});
        invalidate('notifications');
      }}
    >
      {t('notif.markAllRead')}
    </button>
  );
}

export default function NotificationsScreen() {
  useLang();
  return (
    <>
      <AppBar title={t('title.notifications')} maxWidth={680} action={<MarkAllRead />} />
      <div className="page pushed" style={{ maxWidth: 680 }}>
        <Gap h={8} />
        <NotificationList />
      </div>
    </>
  );
}

/** Desktop: the same list in a panel that slides in from the right. Esc, the close
 *  button or a click outside closes it; opening a notification goes to its screen. */
export function NotificationsPanel() {
  useLang();
  const s = useStore();
  return (
    <ModalOverlay className="scrim side-scrim" isOpen={s.notifOpen} isDismissable onOpenChange={(o) => !o && s.setNotifOpen(false)}>
      <Modal className="side-modal">
        <Dialog className="side-panel" aria-label={t('title.notifications')}>
          <div className="row side-panel-head">
            <Heading slot="title" className="h-small grow" style={{ margin: 0 }}>{t('title.notifications')}</Heading>
            <MarkAllRead />
            <button className="ibtn" title={t('common.closeEsc')} onClick={() => s.setNotifOpen(false)}><Icon name="close" color="var(--muted)" /></button>
          </div>
          <div className="side-panel-body"><NotificationList onOpened={() => s.setNotifOpen(false)} /></div>
        </Dialog>
      </Modal>
    </ModalOverlay>
  );
}

function NotificationList({ onOpened }: { onOpened?: () => void }) {
  useLang();
  const s = useStore();
  const q = useNotifications();

  const open = async (n: api.AppNotification) => {
    if (n.unread) {
      await api.markNotificationRead(n.id).catch(() => {});
      invalidate('notifications');
    }
    onOpened?.();
    s.go(n.route || '/home');
  };

  return (
    <>
        {q.error ? (
          <LoadError title={t('notif.loadError')} error={q.error} onRetry={q.reload} />
        ) : !q.data ? (
          <ListSkeleton rows={4} label={t('notif.loading')} />
        ) : q.data.length === 0 ? (
          <EmptyState icon="notifications" title={t('notif.empty.title')} body={t('notif.empty.body')} />
        ) : (
          <div className="col" style={{ gap: 8 }}>
            {q.data.map((n) => (
              <Card key={n.id} pad={14} border={n.unread ? 'var(--violet200)' : undefined} onClick={() => open(n)}>
                <div className="row" style={{ gap: 12, alignItems: 'flex-start' }}>
                  <IconTile icon={api.notificationIcon(n.kind)} fill={n.kind === 'review'} />
                  <div className="grow">
                    <div className="row" style={{ gap: 8 }}>
                      <span className="grow" style={{ fontWeight: n.unread ? 800 : 700, fontSize: 'var(--fs-card-title)' }}>{n.title}</span>
                      <span className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{timeAgo(n.createdAt)}</span>
                    </div>
                    {n.body && <div className="muted clamp" style={{ WebkitLineClamp: 3, fontSize: 'var(--fs-body)', marginTop: 2 }}>{n.body}</div>}
                  </div>
                  {n.unread && <span style={{ marginTop: 6, width: 9, height: 9, borderRadius: '50%', background: 'var(--magenta)', flexShrink: 0 }} />}
                </div>
              </Card>
            ))}
            <div className="muted" style={{ textAlign: 'center', fontSize: 'var(--fs-chip)', paddingTop: 8 }}>{t('notif.kept')}</div>
          </div>
        )}
    </>
  );
}
