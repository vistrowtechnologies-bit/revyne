// lib/features/get_reviews/get_reviews_screen.dart
import { useState } from 'react';
import { QRCodeSVG } from 'qrcode.react';
import { useBusiness } from '../store';
import { reviewLink, reviewQrLink } from '../lib/supabase';
import { QrCodesCard } from '../components/QrCodes';
import { openWhatsApp, reviewRequestMessage, shareLink } from '../lib/options';
import { downloadPoster } from '../lib/pdf';
import { BrandMark, Card, EmptyState, Gap, GradientButton, Icon, IconTile, SectionHeader, SelectChip, useToast } from '../ui';
import { SettingsSheet } from './Account';
import { SearchPicker } from '../components/kit';
import { countryOf, isValidNumber, pickerOrder, waNumber } from '../lib/phone';
import { useDashboard, useReviewRequests, useStore } from '../store';
import { deleteReviewRequest, logReviewRequest } from '../lib/api';
import { invalidate } from '../lib/query';
import { timeAgo } from '../lib/format';
import { ConfirmDialog } from '../ui';

export default function GetReviewsScreen() {
  const [qr, setQr] = useState<string | null>(null); // code of the QR chosen for the poster; null = the main link
  return (
    <div className="page">
      <h1 className="h-medium">Get Reviews</h1>
      <div className="muted" style={{ fontSize: 'var(--fs-card-title)', marginTop: 6 }}>
        Ask every customer — happy or not — to share their experience. They post it on Google themselves.
      </div>
      <Gap h={24} />
      <div className="wide-2">
        <PosterCard qr={qr} />
        <div className="col">
          <div className="hide-wide"><Gap h={24} /></div>
          <SectionHeader title="Ask a customer on WhatsApp" />
          <Gap h={8} />
          <WhatsAppForm />
          <Gap h={16} />
          <RecentRequests />
          {/* The link, review-page settings and link visits show on every width (SCREEN_BRIEF Get Reviews 2 and 5). */}
          <div>
            <Gap h={24} />
            <SectionHeader title="Your review link" />
            <Gap h={8} />
            <LinkCard />
            <Gap h={24} />
            <QrCodesCard selected={qr} onSelect={setQr} />
            <SectionHeader title="Review page" />
            <Gap h={8} />
            <ReviewPageCard />
            <Gap h={24} />
            <SectionHeader title="Who used your link" />
            <Gap h={8} />
            <LinkVisits />
          </div>
        </div>
      </div>
    </div>
  );
}

/** Share button: the device's share sheet, or copy where there is none. */
async function share(name: string, link: string, toast: (m: string) => void) {
  const r = await shareLink({ title: `Review ${name}`, text: reviewRequestMessage(name, link), url: link });
  if (r === 'copied') toast('Review link copied. Paste it where you want to share it.');
  else if (r === 'failed') toast('Could not share the link. Copy it from the review link box.');
}

function PosterCard({ qr }: { qr: string | null }) {
  const b = useBusiness();
  const toast = useToast();
  const link = qr ? reviewQrLink(b.publicSlug, qr) : reviewLink(b.publicSlug);
  const [format, setFormat] = useState<'A5' | 'A4'>('A5');
  const [busy, setBusy] = useState(false);
  return (
    <Card pad={16}>
      {/* Poster preview — mirrors the printed PDF. */}
      <div style={{ padding: 14, background: 'var(--gradient)', borderRadius: 18 }}>
        <div style={{ padding: '22px 20px', background: '#fff', borderRadius: 14, textAlign: 'center', display: 'flex', flexDirection: 'column', alignItems: 'center' }}>
          <div style={{ fontSize: 'var(--fs-section)', fontWeight: 800 }}>{b.name}</div>
          {b.city && <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{b.city}</div>}
          <Gap h={14} />
          <div style={{ fontSize: 'var(--fs-section)', fontWeight: 800, color: 'var(--violet)', lineHeight: 1.25 }}>Share your experience<br />on Google</div>
          <Gap h={14} />
          <div style={{ padding: 10, border: '1.5px solid var(--line)', borderRadius: 16 }}>
            <QRCodeSVG value={link} size={150} level="M" />
          </div>
          <Gap h={10} />
          <div style={{ fontWeight: 700, fontSize: 'var(--fs-chip)' }}>Scan with your phone camera</div>
          <Gap h={10} />
          <BrandMark size={18} />
        </div>
      </div>
      <Gap h={16} />
      <div className="row" style={{ gap: 8 }}>
        {(['A5', 'A4'] as const).map((f) => <SelectChip key={f} label={f} selected={format === f} onClick={() => setFormat(f)} />)}
        <div className="grow" />
        <button className="tbtn" onClick={() => share(b.name, link, toast)}><Icon name="share" />Share link</button>
        <button className="ibtn" title="Copy link" onClick={() => { navigator.clipboard?.writeText(link); toast('Review link copied'); }}>
          <Icon name="link" color="var(--violet)" />
        </button>
      </div>
      <Gap h={8} />
      <GradientButton
        label="Download poster PDF"
        icon="download"
        busy={busy}
        onClick={async () => {
          setBusy(true);
          try {
            await downloadPoster(b, link, format);
          } catch {
            toast('Could not create the poster. Please try again.');
          } finally {
            setBusy(false);
          }
        }}
      />
    </Card>
  );
}

function WhatsAppForm() {
  const b = useBusiness();
  const toast = useToast();
  const link = reviewLink(b.publicSlug);
  const [name, setName] = useState('');
  const [phone, setPhone] = useState('');
  // Step 4: country code picker (India by default).
  const [country, setCountry] = useState('IN');
  const [picking, setPicking] = useState(false);
  const c = countryOf(country);
  const valid = isValidNumber(c, phone);
  const message = reviewRequestMessage(b.name, link, name);
  return (
    <Card>
      <div className="field">
        <span className="lead"><Icon name="person" /></span>
        <input className="input has-icon" placeholder="Customer name (optional)" value={name} onChange={(e) => setName(e.target.value)} />
      </div>
      <Gap h={12} />
      <div className="row" style={{ gap: 8 }}>
        <button className="cc-btn" onClick={() => setPicking(true)} aria-label={`Country code: ${c.name}, +${c.dial}. Change`}>
          <Icon name="call" size={20} color="var(--muted)" />
          <b>+{c.dial}</b>
          <Icon name="expand_more" size={18} color="var(--muted)" />
        </button>
        <input className="input" inputMode="tel" aria-label="Customer's WhatsApp number" placeholder="WhatsApp number" value={phone} onChange={(e) => setPhone(e.target.value)} />
      </div>
      {phone.trim() && !valid && <div style={{ color: 'var(--danger)', fontSize: 'var(--fs-chip)', marginTop: 6 }}>Enter a {c.min === c.max ? c.min : `${c.min}–${c.max}`}-digit {c.name} number.</div>}
      {picking && (
        <SearchPicker
          title="Country code"
          searchLabel="Search countries"
          options={pickerOrder().map((x) => ({ value: x.code, label: x.name, hint: `+${x.dial}` }))}
          value={country}
          onPick={(v) => { setCountry(v); setPicking(false); }}
          onClose={() => setPicking(false)}
        />
      )}
      <Gap h={16} />
      <div style={{ padding: 14, background: 'var(--violet50)', borderRadius: 14 }}>
        <div style={{ fontSize: 'var(--fs-caption)', fontWeight: 800, color: 'var(--violet700)', letterSpacing: 0.8 }}>MESSAGE PREVIEW</div>
        <div style={{ marginTop: 6, fontSize: 'var(--fs-body)', lineHeight: 1.45, wordBreak: 'break-word' }}>{message}</div>
      </div>
      <Gap h={16} />
      <GradientButton
        label="Open in WhatsApp"
        icon="send"
        onClick={
          valid
            ? () => {
                const to = waNumber(c, phone);
                openWhatsApp(message, to, { international: true }); // first, inside the click, so the browser allows the new tab
                logReviewRequest(b.id, { name, phone: to, country: c.code })
                  .then(() => invalidate('requests'))
                  .catch(() => toast("WhatsApp opened, but this request couldn't be added to your list."));
                setName('');
                setPhone('');
              }
            : undefined
        }
      />
      <Gap h={8} />
      <div className="muted" style={{ fontSize: 'var(--fs-chip)', textAlign: 'center' }}>You press send in your own WhatsApp. Only message customers who visited you.</div>
    </Card>
  );
}

/** The public review link as text, with copy and open. */
function LinkCard() {
  const b = useBusiness();
  const toast = useToast();
  const link = reviewLink(b.publicSlug);
  return (
    <Card pad={16}>
      <div className="row" style={{ gap: 12 }}>
        <IconTile icon="link" size={40} />
        <div className="grow" style={{ minWidth: 0 }}>
          <div className="ellipsis" style={{ fontWeight: 700, fontSize: 'var(--fs-body)' }} title={link}>{link}</div>
          <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>Every rating gets the option to post on Google.</div>
        </div>
        <button className="ibtn" title="Share link" aria-label="Share link" onClick={() => share(b.name, link, toast)}>
          <Icon name="share" color="var(--violet)" />
        </button>
        <button className="ibtn" title="Copy link" onClick={() => { navigator.clipboard?.writeText(link); toast('Review link copied'); }}>
          <Icon name="content_copy" color="var(--violet)" />
        </button>
        <button className="ibtn" title="Open review page" onClick={() => window.open(link, '_blank', 'noopener')}>
          <Icon name="open_in_new" color="var(--violet)" />
        </button>
      </div>
    </Card>
  );
}

/** Shortcut to the review page's products, tone and languages. */
function ReviewPageCard() {
  const b = useBusiness();
  const [open, setOpen] = useState(false);
  const products = b.products?.length ?? 0;
  const langs = b.reviewLanguages?.length ?? 0;
  return (
    <>
      <Card pad={16} onClick={() => setOpen(true)}>
        <div className="row" style={{ gap: 12 }}>
          <IconTile icon="tune" size={40} />
          <div className="grow">
            <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>Products, tone & languages</div>
            <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>
              {products} product{products === 1 ? '' : 's'} · {langs} language{langs === 1 ? '' : 's'} · what customers see when they write a review
            </div>
          </div>
          <Icon name="chevron_right" color="var(--muted)" />
        </div>
      </Card>
      {open && <SettingsSheet onClose={() => setOpen(false)} />}
    </>
  );
}

/** Step 4: how the review link is doing, from RevYne's own visit data (no Google calls).
 *  RevYne has one link, so QR scans and link opens are counted together. */
function LinkVisits() {
  const s = useStore();
  const q = useDashboard();
  const d = q.data;
  return (
    <Card pad={16} onClick={() => s.go('reviews', 'tab=visits')}>
      {!d ? (
        <div className="muted" style={{ fontSize: 'var(--fs-body)' }}>{q.error ? "Couldn't load visits." : 'Loading visits…'}</div>
      ) : (
        <>
          <div className="visit-stats">
            <div><b>{d.visits7d}</b><span>visits this week</span></div>
            <div><b>{d.google7d}</b><span>went on to Google</span></div>
            <div><b>{d.visitsTotal}</b><span>visits in total</span></div>
          </div>
          <div className="muted" style={{ fontSize: 'var(--fs-chip)', marginTop: 8 }}>QR scans and link opens are counted together. Tap to see each visit.</div>
        </>
      )}
    </Card>
  );
}

/** Step 4: review requests the owner opened in WhatsApp (owner-only, kept 90 days). */
function RecentRequests() {
  const b = useBusiness();
  const toast = useToast();
  const q = useReviewRequests();
  const [del, setDel] = useState<string | null>(null);
  const link = reviewLink(b.publicSlug);
  const shown = (q.data ?? []).slice(0, 10);
  const pretty = (phone: string, country: string) => {
    const dial = countryOf(country).dial;
    return phone.startsWith(dial) ? `+${dial} ${phone.slice(dial.length)}` : `+${phone}`;
  };
  return (
    <div className="col">
      <SectionHeader title="Recent requests" />
      <Gap h={8} />
      {q.data && q.data.length === 0 && !q.error ? (
        <EmptyState icon="send" title="Start collecting reviews" body="Send your first request: type a number above and open WhatsApp. Each request is listed here so you can see who you asked." />
      ) : (
      <Card pad={q.data && q.data.length ? '6px 0' : 16}>
        {q.error ? (
          <div className="muted" style={{ fontSize: 'var(--fs-body)' }}>Couldn't load your requests. <button className="tbtn" onClick={q.reload}>Try again</button></div>
        ) : !q.data ? (
          <div className="muted" style={{ fontSize: 'var(--fs-body)' }}>Loading…</div>
        ) : q.data.length === 0 ? null : (
          shown.map((r) => (
            <div key={r.id} className="row req-row">
              <div className="grow" style={{ minWidth: 0 }}>
                <div className="ellipsis" style={{ fontWeight: 700, fontSize: 'var(--fs-body)' }}>{r.name || 'Customer'}</div>
                <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{pretty(r.phone, r.country)} · {timeAgo(r.createdAt)}</div>
              </div>
              <button className="tbtn" onClick={() => openWhatsApp(reviewRequestMessage(b.name, link, r.name ?? ''), r.phone, { international: true })}>Ask again</button>
              <button className="ibtn" title="Delete from list" aria-label={`Delete ${r.name || 'this request'} from the list`} onClick={() => setDel(r.id)}>
                <Icon name="delete" size={20} color="var(--muted)" />
              </button>
            </div>
          ))
        )}
      </Card>
      )}
      <div className="muted" style={{ fontSize: 'var(--fs-chip)', marginTop: 6 }}>Only you can see this list. Entries are deleted after 90 days.</div>
      {del && (
        <ConfirmDialog
          title="Delete this request from your list?"
          body="It is removed from RevYne for good. Messages already in WhatsApp are not affected."
          action="Delete"
          danger
          onCancel={() => setDel(null)}
          onConfirm={async () => {
            const id = del;
            setDel(null);
            try {
              await deleteReviewRequest(id);
              invalidate('requests');
            } catch {
              toast('Could not delete right now. Please try again.');
            }
          }}
        />
      )}
    </div>
  );
}
