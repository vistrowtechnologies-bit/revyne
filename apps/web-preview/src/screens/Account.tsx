// lib/features/account/account_screen.dart + theme_picker.dart + business_settings_sheet.dart
import { lazy, Suspense, useEffect, useRef, useState, type ReactNode } from 'react';
import { useBusiness, useMyPhoto, useProfile, useStore, useSubscription, useUser } from '../store';
import { invalidate } from '../lib/query';
import { supabase } from '../lib/supabase';
import * as api from '../lib/api';
import { palettes, gradientOf } from '../theme';
import { BrandMark, Card, ConfirmDialog, Gap, Icon, SectionHeader, Sheet, StatusPill, useToast } from '../ui';
import { UserAvatar } from '../widgets';
import { Preferences } from '../components/Preferences';
import { SPLIT_QUERY, useMedia } from '../lib/useMedia';
import { FieldCard, FillSection } from '../components/kit';
import { FestivalToggles } from '../components/FestivalPosts';
import { useFestivalReligions } from '../lib/festivalReligions';
import { usePostingTime } from '../lib/postingTimeStore';
import { SLOTS } from '../lib/postingTime';
import { billingHistory, filledCount, googleItems, planView, reviewPageItems, type FillItem } from '../lib/account';
import { getLang, setLang, t, useLang, type Lang } from '../i18n';
import { REPLY_TONES, REVIEW_LANGUAGES, reviewLangName, toneName } from '../lib/options';

const ReplySettingsSheet = lazy(() => import('../components/ReplySettings'));
const HelpSheet = lazy(() => import('../components/HelpSheet'));
import '../styles.account.css';

function Row({ icon, label, value, onClick, color }: { icon: string; label: string; value?: string; onClick?: () => void; color?: string }) {
  return (
    <button className={`list-row${onClick ? ' tap' : ''}`} onClick={onClick} disabled={!onClick} style={{ cursor: onClick ? 'pointer' : 'default' }}>
      <Icon name={icon} size={22} color={color ?? 'var(--violet)'} />
      <span className="grow" style={{ fontWeight: 700, fontSize: 'var(--fs-card-title)', color: color ?? 'var(--ink)' }}>{label}</span>
      {value && <span className="muted">{value}</span>}
      {onClick && <Icon name="chevron_right" color="var(--outline)" style={{ marginLeft: 6 }} />}
    </button>
  );
}

function Group({ rows }: { rows: ReactNode[] }) {
  return (
    <Card pad={0} className="flat">
      {rows.map((r, i) => (
        <div key={i}>
          {r}
          {i !== rows.length - 1 && <hr className="divider" style={{ marginLeft: 54 }} />}
        </div>
      ))}
    </Card>
  );
}

export default function AccountScreen() {
  useLang();
  const s = useStore();
  const b = useBusiness();
  const user = useUser();
  const photo = useMyPhoto();
  const toast = useToast();
  const [sheet, setSheet] = useState<'theme' | 'photo' | 'lang' | null>(null);
  const [dialog, setDialog] = useState<'delete' | null>(null);
  const [help, setHelp] = useState(false);
  const [deleting, setDeleting] = useState(false);
  const file = useRef<HTMLInputElement>(null);
  const current = palettes.find((p) => p.id === s.paletteId)!;
  const google = api.googlePhotoUrl(user.user_metadata);
  const usingOwn = !!photo.data && photo.data !== google && photo.data.includes('/avatars/');

  const changePhoto = async (blob: Blob | 'google') => {
    try {
      await api.setProfilePhoto(blob);
      invalidate('photo');
      toast(blob === 'google' ? t('account.toast.googlePhoto') : t('account.toast.photoUpdated'));
    } catch (e) {
      toast((e as Error).message);
    }
  };

  // D1.4: desktop (>= 1100 px) shows a section list on the left and the chosen section on the right.
  const wide = useMedia(SPLIT_QUERY);
  const asked = s.query.get('section');
  // 'review' was the D1.4 id; it now lives inside Preferences.
  const section: Section = asked === 'review' ? 'preferences' : SECTIONS.some(([id]) => id === asked) ? (asked as Section) : 'profile';
  const sub = useSubscription();
  // On phones the sections are one list: the menu's "My plan" and "Preferences" scroll to theirs.
  useEffect(() => {
    if (!wide && (asked === 'plan' || asked === 'preferences')) document.getElementById(`acct-${asked}`)?.scrollIntoView({ block: 'start' }); // not-an-icon
  }, [wide, asked]);
  const plan = sub.data !== undefined ? planView(sub.data, new Date()) : null;

  const profileCard = (
      <Card>
        <div className="row" style={{ gap: 16 }}>
          <button onClick={() => setSheet('photo')} style={{ position: 'relative' }} aria-label={t('account.changePhotoAria')}>
            <UserAvatar size={60} />
            <span style={{ position: 'absolute', right: -2, bottom: -2, width: 24, height: 24, borderRadius: '50%', background: 'var(--violet)', border: '2px solid #fff', display: 'grid', placeItems: 'center', color: '#fff' }}>
              <Icon name="photo_camera" fill size={13} />
            </span>
          </button>
          <div className="grow" style={{ minWidth: 0 }}>
            <div style={{ fontWeight: 800, fontSize: 'var(--fs-section)' }}>{(user.user_metadata?.full_name as string) ?? t('nav.yourAccount')}</div>
            <div className="muted ellipsis">{user.email}</div>
            {plan && <div style={{ marginTop: 6 }}><StatusPill label={plan.name} bg="var(--violet50)" fg="var(--violet700)" /></div>}
          </div>
        </div>
      </Card>
  );
  const helpRows = [
    <Row icon="support_agent" label={t('account.helpContact')} onClick={() => setHelp(true)} />,
    <Row icon="privacy_tip" label={t('account.privacyPolicy')} onClick={() => window.open('https://vistrow.com/privacy-policy', '_blank', 'noopener')} />,
    <Row icon="description" label={t('account.termsOfService')} onClick={() => window.open('https://vistrow.com/terms', '_blank', 'noopener')} />,
  ];
  const accountRows = [
    <Row icon="logout" label={t('nav.signOut')} onClick={() => supabase.auth.signOut()} />,
    <Row icon="delete" label={deleting ? t('account.deleting') : t('account.deleteAccount')} color="var(--danger)" onClick={deleting ? undefined : () => setDialog('delete')} />,
  ];
  const footer = (
    <>
      <div style={{ display: 'flex', justifyContent: 'center' }}><BrandMark size={22} /></div>
      <div className="muted" style={{ textAlign: 'center', fontSize: 'var(--fs-chip)', marginTop: 6 }}>{t('account.madeBy')}</div>
    </>
  );

  const layout = wide ? (
    <div className="acct-split">
      <nav className="acct-nav" aria-label={t('account.sectionsAria')}>
        {SECTIONS.map(([id, icon, label]) => (
          <button key={id} className={`acct-nav-item${section === id ? ' on' : ''}`} aria-current={section === id ? 'page' : undefined} onClick={() => s.go('account', `section=${id}`)}>
            <Icon name={icon} fill={section === id} />
            {t(label)}
          </button>
        ))}
      </nav>
      <section className="acct-pane">
        {section === 'profile' && (
          <>
            <h2 className="h-small">{t('account.profile')}</h2>
            <Gap h={16} />
            {profileCard}
            <Gap h={16} />
            <Group rows={[<Row icon="storefront" label={b.name} value={b.city ?? undefined} />]} />
          </>
        )}
        {section === 'preferences' && (
          <>
            <h2 className="h-small">{t('nav.preferences')}</h2>
            <div className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 4 }}>{t('account.prefsIntro')}</div>
            <Gap h={20} />
            <PreferencesPanel />
          </>
        )}
        {section === 'plan' && (
          <>
            <h2 className="h-small">{t('account.planBilling')}</h2>
            <Gap h={16} />
            <PlanPanel />
          </>
        )}
        {section === 'appearance' && (
          <>
            <h2 className="h-small">{t('account.appearance')}</h2>
            <div className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 2 }}>{t('account.appearanceIntro')}</div>
            <Gap h={16} />
            <ThemeList onPick={(id) => s.setPalette(id)} />
            <Gap h={24} />
            <Group rows={[<Row icon="language" label={t('account.appLanguage')} value={t(getLang() === 'hi' ? 'lang.hindi' : 'lang.english')} onClick={() => setSheet('lang')} />]} />
          </>
        )}
        {section === 'legal' && (
          <>
            <h2 className="h-small">{t('account.helpLegal')}</h2>
            <Gap h={16} />
            <Group rows={helpRows} />
          </>
        )}
        {section === 'account' && (
          <>
            <h2 className="h-small">{t('account.signOutDelete')}</h2>
            <Gap h={16} />
            <Group rows={accountRows} />
            <Gap h={16} />
            <DeleteInfo />
            <Gap h={24} />
            {footer}
          </>
        )}
      </section>
    </div>
  ) : (
    <>
      <Gap h={24} />
      {profileCard}
      <Gap h={24} />
      <SectionHeader title={t('account.business')} />
      <Gap h={8} />
      <Group
        rows={[
          <Row icon="storefront" label={b.name} value={b.city ?? undefined} />,
          <Row icon="description" label={t('account.monthlyReports')} onClick={() => s.go('report')} />,
          <Row icon="bookmarks" label={t('nav.replyTemplates')} onClick={() => s.go('templates')} />,
          <Row icon="palette" label={t('account.appColour')} value={t(`theme.${current.id}`)} onClick={() => setSheet('theme')} />,
          <Row icon="language" label={t('account.appLanguage')} value={t(getLang() === 'hi' ? 'lang.hindi' : 'lang.english')} onClick={() => setSheet('lang')} />,
          <Row icon="history" label={t('nav.activityLog')} onClick={() => s.go('activity')} />,
          <Row icon="notifications" label={t('account.notifications')} onClick={() => s.go('notifications')} />,
        ]}
      />
      <Gap h={24} />
      <div id="acct-preferences" style={{ scrollMarginTop: 12 }}><SectionHeader title={t('nav.preferences')} /></div>
      <Gap h={8} />
      <PreferencesPanel />
      <Gap h={24} />
      <div id="acct-plan" style={{ scrollMarginTop: 12 }}><SectionHeader title={t('account.planBilling')} /></div>
      <Gap h={8} />
      <PlanPanel />
      <Gap h={24} />
      <SectionHeader title={t('account.helpLegal')} />
      <Gap h={8} />
      <Group rows={helpRows} />
      <Gap h={24} />
      <Group rows={accountRows} />
      <Gap h={24} />
      {footer}
    </>
  );

  return (
    <div className={`page${wide ? ' account-page' : ''}`} style={wide ? undefined : { maxWidth: 680 }}>
      <h1 className="h-medium">{t('nav.account')}</h1>
      {wide && <Gap h={24} />}
      {layout}

      <input
        ref={file}
        type="file"
        accept="image/*"
        hidden
        onChange={async (e) => {
          const f = e.target.files?.[0];
          e.target.value = '';
          if (!f) return;
          try {
            const { blob } = await api.shrinkImage(new File([f], f.name, { type: 'image/jpeg' }), 512);
            await changePhoto(blob);
          } catch {
            toast(t('account.toast.photoFailed'));
          }
        }}
      />

      {help && (
        <Suspense fallback={null}>
          <HelpSheet onClose={() => setHelp(false)} />
        </Suspense>
      )}

      {sheet === 'photo' && (
        <Sheet label={t('account.photoTitle')} onClose={() => setSheet(null)}>
          <div style={{ fontWeight: 800, fontSize: 'var(--fs-section)', marginBottom: 8 }}>{t('account.photoTitle')}</div>
          <Row icon="photo_library" label={t('account.choosePhoto')} onClick={() => { setSheet(null); file.current?.click(); }} />
          {google && usingOwn && <Row icon="account_circle" label={t('account.useGooglePhoto')} onClick={() => { setSheet(null); changePhoto('google'); }} />}
        </Sheet>
      )}


      {sheet === 'lang' && (
        <Sheet label={t('account.appLanguage')} onClose={() => setSheet(null)}>
          <h2 className="h-small">{t('account.appLanguage')}</h2>
          <Gap h={12} />
          {(['en', 'hi'] as Lang[]).map((l) => (
            <button key={l} className="list-row tap" style={{ cursor: 'pointer' }} onClick={() => { setLang(l); setSheet(null); }} aria-pressed={getLang() === l}>
              <span className="grow" style={{ fontWeight: 700, fontSize: 'var(--fs-card-title)' }}>{t(l === 'hi' ? 'lang.hindi' : 'lang.english', undefined, l)}</span>
              {getLang() === l && <Icon name="check" color="var(--violet)" />}
            </button>
          ))}
          <div className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 12 }}>{t('lang.betaNote')}</div>
        </Sheet>
      )}

      {sheet === 'theme' && (
        <Sheet label={t('account.appColour')} onClose={() => setSheet(null)}>
          <h2 className="h-small">{t('account.appColour')}</h2>
          <div className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 2 }}>{t('account.appearanceIntro')}</div>
          <Gap h={16} />
          <ThemeList onPick={(id) => { setSheet(null); s.setPalette(id); }} />
        </Sheet>
      )}

      {dialog === 'delete' && (
        <ConfirmDialog
          title={t('account.deleteConfirm.title')}
          body={t('account.deleteConfirm.body')}
          action={t('account.deleteConfirm.action')}
          danger
          onCancel={() => setDialog(null)}
          onConfirm={async () => {
            setDialog(null);
            setDeleting(true);
            try {
              await api.deleteAccount();
            } catch (e) {
              toast((e as Error).message || t('account.toast.deleteFailed'));
              setDeleting(false);
            }
          }}
        />
      )}
    </div>
  );
}

type Section = 'profile' | 'preferences' | 'plan' | 'appearance' | 'legal' | 'account';
const SECTIONS: [Section, string, string][] = [
  ['profile', 'person', 'account.profile'],
  ['preferences', 'tune', 'nav.preferences'],
  ['plan', 'stars', 'account.planBilling'],
  ['appearance', 'palette', 'account.appearance'],
  ['legal', 'support_agent', 'account.helpLegal'],
  ['account', 'logout', 'account.signOutDelete'],
];

/** The five colour themes (phone sheet and desktop pane). */
function ThemeList({ onPick }: { onPick: (id: string) => void }) {
  const s = useStore();
  return (
    <div className="col" style={{ gap: 8 }}>
      {palettes.map((p) => {
        const on = p.id === s.paletteId;
        return (
          <button
            key={p.id}
            className="row"
            aria-pressed={on}
            onClick={() => onPick(p.id)}
            style={{ padding: 12, gap: 16, borderRadius: 18, background: on ? p.shade50 : '#fff', border: `${on ? 2 : 1}px solid ${on ? p.primary : 'var(--line)'}`, textAlign: 'left' }}
          >
            <span style={{ width: 64, height: 44, borderRadius: 12, background: gradientOf(p), padding: 7, display: 'flex', alignItems: 'flex-end' }}>
              <span style={{ width: 26, height: 8, borderRadius: 4, background: '#fff' }} />
            </span>
            <span className="grow" style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{t(`theme.${p.id}`)}</span>
            {[p.shade100, p.primary, p.shade700].map((c, i) => <span key={i} style={{ width: 14, height: 14, borderRadius: '50%', background: c, marginLeft: 4 }} />)}
            <Icon name={on ? 'check_circle' : 'radio_button_unchecked'} fill={on} color={on ? p.primary : 'var(--line)'} style={{ marginLeft: 8 }} />
          </button>
        );
      })}
    </div>
  );
}

/** Products, reply tone and review languages (the only columns owners edit directly).
 *  Also opened from Get Reviews on desktop. */
export function SettingsSheet({ onClose }: { onClose: () => void }) {
  useLang();
  const [busy, setBusy] = useState(false);
  return (
    <Sheet label={t('account.settings.title')} onClose={() => !busy && onClose()}>
      <h2 className="h-small">{t('account.settings.title')}</h2>
      <Gap h={24} />
      <BusinessSettingsForm onSaved={onClose} onBusy={setBusy} />
    </Sheet>
  );
}

function BusinessSettingsForm({ onSaved, onBusy, hideTone }: { onSaved: () => void; onBusy?: (b: boolean) => void; hideTone?: boolean }) {
  useLang();
  const b = useBusiness();
  const toast = useToast();
  const [products, setProducts] = useState(b.products);
  const [tone, setTone] = useState(b.replyTone);
  const [languages, setLanguages] = useState(b.reviewLanguages);
  const [busy, setBusyState] = useState(false);
  const setBusy = (v: boolean) => { setBusyState(v); onBusy?.(v); };
  return (
    <Preferences
      compact
      hideTone={hideTone}
      products={products}
      setProducts={setProducts}
      tone={tone}
      setTone={setTone}
      languages={languages}
      setLanguages={setLanguages}
      error={null}
      busy={busy}
      saveLabel={t('account.settings.saveChanges')}
      onSave={async () => {
        setBusy(true);
        try {
          await api.updatePreferences(b.id, { products, reviewLanguages: languages, replyTone: tone });
          invalidate('business');
          setBusy(false);
          onSaved();
        } catch {
          setBusy(false);
          toast(t('account.settings.saveFailed'));
        }
      }}
    />
  );
}

// ── Step 6: Preferences, plan, delete ──────────────────────────────────────────

const toneLabel = (v: string) => toneName(v, REPLY_TONES.find(([id]) => id === v)?.[1] ?? v);
const langLabel = (c: string) => reviewLangName(c, REVIEW_LANGUAGES.find(([id]) => id === c)?.[1] ?? c);

function FillRows({ items }: { items: FillItem[] }) {
  return (
    <div className="pref-rows">
      {items.map((i) => (
        <div key={i.key} className="pref-row">
          <span className="pref-label">{i.label}</span>
          <span className={`pref-value${i.filled ? '' : ' empty'}`}>{i.filled ? i.value : t('kit.notAdded')}</span>
        </div>
      ))}
    </div>
  );
}

/** Spec 9: accordions with fill counters, counted from real data only. */
function PreferencesPanel() {
  useLang();
  const s = useStore();
  const b = useBusiness();
  const profile = useProfile();
  const toast = useToast();
  const [replyOpen, setReplyOpen] = useState(false);
  const [slot, setSlot] = usePostingTime();
  const [religions] = useFestivalReligions();
  const review = reviewPageItems(b, toneLabel, langLabel);
  const google = profile.data ? googleItems(profile.data.profile) : null;
  return (
    <div className="col" style={{ gap: 12 }}>
      <FillSection icon="qr_code_2" title={t('account.pref.review.title')} description={t('account.pref.review.desc')} done={filledCount(review)} total={review.length}>
        {/* Pencil, then a tick to save or a cross to cancel: the tone saves on its own (SCREEN_BRIEF Preferences). */}
        <FieldCard
          icon="chat_bubble"
          label={t('account.replyTone')}
          value={b.replyTone}
          options={REPLY_TONES.map(([v, l]) => ({ value: v, label: toneName(v, l) }))}
          onSave={async (v) => {
            await api.updatePreferences(b.id, { products: b.products, reviewLanguages: b.reviewLanguages, replyTone: v });
            invalidate('business');
            toast(t('account.toast.toneSaved'));
          }}
        />
        <Gap h={12} />
        <BusinessSettingsForm hideTone key={b.id + b.products.join('|') + b.replyTone + b.reviewLanguages.join('|')} onSaved={() => toast(t('account.toast.saved'))} />
      </FillSection>
      <FillSection icon="schedule_send" title={t('account.pref.posting.title')} description={t('account.pref.posting.desc')} done={slot === 'none' ? 0 : 1} total={1}>
        <FieldCard
          icon="event_available"
          label={t('account.pref.postingTime')}
          value={slot}
          options={SLOTS.map((x) => ({ value: x.value, label: t(`slot.${x.value}`) }))}
          onSave={async (v) => {
            setSlot(v as typeof slot);
            toast(v === 'none' ? t('account.toast.noPostingTime') : t('account.toast.postingTimeSaved'));
          }}
        />
      </FillSection>
      <FillSection icon="campaign" title={t('account.pref.festival.title')} description={t('account.pref.festival.desc')} done={religions.length} total={6} unit="on">
        <FestivalToggles />
      </FillSection>
      {b.isVerified && (google ? (
        <FillSection icon="storefront" title={t('account.pref.googleBasics.title')} description={t('account.pref.googleBasics.desc')} done={filledCount(google)} total={google.length}>
          <FillRows items={google} />
          <Gap h={12} />
          <button className="tbtn" onClick={() => s.go('google')}><Icon name="edit" />{t('account.pref.editOnGoogle')}</button>
        </FillSection>
      ) : (
        <Card className="flat"><div className="muted" style={{ fontSize: 'var(--fs-body)' }}>{profile.error ? t('account.pref.googleLoadError') : t('account.pref.googleLoading')}</div></Card>
      ))}
      <Group rows={[<Row icon="auto_awesome" label={t('account.pref.aiReply')} value={t('account.pref.byRating')} onClick={() => setReplyOpen(true)} />]} />
      {replyOpen && (
        <Suspense fallback={null}>
          <ReplySettingsSheet onClose={() => setReplyOpen(false)} />
        </Suspense>
      )}
    </div>
  );
}

/** RevYne's own subscriptions row; no prices or refund terms are invented here. */
function PlanPanel() {
  useLang();
  const sub = useSubscription();
  if (sub.data === undefined) {
    return <Card className="flat"><div className="muted" style={{ fontSize: 'var(--fs-body)' }}>{sub.error ? t('plan.loadError') : t('plan.loading')}</div></Card>;
  }
  const v = planView(sub.data, new Date());
  const tone = { ok: ['var(--success-soft)', 'var(--success)'], warn: ['var(--amber-soft)', 'var(--amber-ink)'], bad: ['var(--danger-soft)', 'var(--danger)'], neutral: ['var(--violet50)', 'var(--violet700)'] }[v.tone];
  const bill = billingHistory(sub.data);
  const free = !sub.data || sub.data.plan === 'free';
  return (
    <div className="col" style={{ gap: 12 }}>
      <Card>
        <div className="row" style={{ gap: 12 }}>
          <span className="kit-fill-icon"><Icon name="stars" size={22} /></span>
          <div className="grow" style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{v.name}</div>
          <StatusPill label={v.pill} bg={tone[0]} fg={tone[1]} />
        </div>
        <Gap h={10} />
        {v.lines.map((l) => <div key={l} className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 2 }}>{l}</div>)}
        {v.manageUrl && (
          <>
            <Gap h={12} />
            <a className="btn-card" href={v.manageUrl} target="_blank" rel="noopener noreferrer"><Icon name="open_in_new" />{t('plan.cancelInPlay')}</a>
          </>
        )}
      </Card>
      <Card>
        <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{t('plan.billingHistory')}</div>
        {bill.lines.map((l) => <div key={l} className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 4 }}>{l}</div>)}
        {bill.url && <a className="tbtn" style={{ marginTop: 8 }} href={bill.url} target="_blank" rel="noopener noreferrer"><Icon name="open_in_new" />{bill.linkLabel}</a>}
      </Card>
      {free && (
        <Card className="flat">
          <div className="row" style={{ gap: 12 }}>
            <span className="kit-fill-icon"><Icon name="schedule_send" size={22} /></span>
            <div className="grow">
              <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{t('plan.comingSoon.title')}</div>
              <div className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 2 }}>{t('plan.comingSoon.body')}</div>
            </div>
          </div>
        </Card>
      )}
    </div>
  );
}

/** What account deletion removes (matches the account-delete function and the table cascades). */
function DeleteInfo() {
  useLang();
  const gone = ['account', 'business', 'visits', 'requests', 'photos', 'access'].map((k) => t(`account.deleteInfo.${k}`));
  return (
    <Card className="flat">
      <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{t('account.deleteInfo.title')}</div>
      <ul className="delete-list">{gone.map((g) => <li key={g}>{g}</li>)}</ul>
      <div className="muted" style={{ fontSize: 'var(--fs-body)' }}>{t('account.deleteInfo.note')}</div>
    </Card>
  );
}
