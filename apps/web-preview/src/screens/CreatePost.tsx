// lib/features/google_content/create_post_screen.dart
import { useRef, useState } from 'react';
import { useBusiness, useScheduled, useStore, useSuggestion } from '../store';
import { nextSlotTime } from '../lib/postingTime';
import { usePostingTime } from '../lib/postingTimeStore';
import { invalidate } from '../lib/query';
import * as api from '../lib/api';
import { whenLabel } from '../lib/format';
import { ConfirmDialog, Gap, GradientButton, Icon, SectionHeader, SelectChip, useToast } from '../ui';
import { AppBar } from './AppBar';
import PosterStudio from '../components/PosterStudio';

const HINT: Record<api.PostTypeApi, string> = {
  STANDARD: 'News, new work, or anything customers should know.',
  OFFER: 'A discount or deal, with dates. Only offer what you will honour.',
  EVENT: 'Something happening on set dates.',
};

function Counted({ value, max, rows, onChange, placeholder }: { value: string; max: number; rows?: number; onChange: (v: string) => void; placeholder: string }) {
  return (
    <div>
      {rows ? (
        <textarea className="input" rows={rows} value={value} maxLength={max} placeholder={placeholder} onChange={(e) => onChange(e.target.value)} />
      ) : (
        <input className="input" value={value} maxLength={max} placeholder={placeholder} onChange={(e) => onChange(e.target.value)} />
      )}
      <div className="counter">{value.length}/{max}</div>
    </div>
  );
}

const localInput = (d: Date) => `${api.isoDate(d)}T${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
const pretty = (iso: string) => (iso ? new Date(`${iso}T00:00:00`).toLocaleDateString('en-IN') : 'Pick date');

export default function CreatePostScreen() {
  const s = useStore();
  const b = useBusiness();
  const toast = useToast();
  // From Home's "This week's idea": ?suggestion=<id> prefills the form (the owner still edits and confirms).
  const sugId = s.query.get('suggestion');
  const sugQ = useSuggestion();
  const sug = sugId && sugQ.data?.id === sugId ? sugQ.data : null;
  const filled = useRef(false);
  // From the Next post card's Edit: ?edit=<scheduled id>. Google does not let apps edit a scheduled post, so the old one
  // is cancelled only after the new one has been scheduled (the owner confirms it again like any other post).
  const editId = s.query.get('edit');
  const sched = useScheduled();
  const editing = editId ? sched.data?.find((x) => x.id === editId && x.status === 'pending') ?? null : null;
  const editFilled = useRef(false);
  const [form, setForm] = useState<api.PostForm>({ type: 'STANDARD', summary: '', title: '', startDate: '', endDate: '', couponCode: '', terms: '', button: 'CALL', buttonUrl: '' });
  const set = (p: Partial<api.PostForm>) => setForm((f) => ({ ...f, ...p }));
  // ?topic=<text> (e.g. from a keyword's "Write a post about this") only prefills the brief, never the post text.
  // URLSearchParams.get already URL-decodes, so no second decodeURIComponent (it would break a literal %).
  const [brief, setBrief] = useState(() => (s.query.get('topic') ?? '').slice(0, 600)); // not-an-icon
  const [studio, setStudio] = useState(false); // poster studio open
  const [drafting, setDrafting] = useState(false);
  const [photo, setPhoto] = useState<{ blob: Blob; png: boolean; url: string } | null>(null);
  const [scheduleAt, setScheduleAt] = useState<Date | null>(null);
  const [picking, setPicking] = useState(false);
  const [slot] = usePostingTime();
  const [confirm, setConfirm] = useState(false);
  const [posting, setPosting] = useState(false);
  const file = useRef<HTMLInputElement>(null);
  if (editing && !editFilled.current) {
    editFilled.current = true;
    setForm((f) => ({ ...f, type: (editing.type as api.PostForm['type']) ?? 'STANDARD', summary: editing.summary, title: editing.title ?? '' }));
    setScheduleAt(editing.publishAt > new Date() ? editing.publishAt : null);
  }
  if (sug && !filled.current) {
    filled.current = true;
    setForm((f) => ({ ...f, type: 'STANDARD', summary: sug.summary }));
    setBrief(sug.topic);
  }
  const t = form.type;
  const needsLink = api.POST_BUTTONS.find((x) => x.api === form.button)?.needsLink;
  const today = api.isoDate(new Date());

  const draft = async () => {
    if (!brief.trim()) return toast('Write a line about what you want to share.');
    setDrafting(true);
    try {
      set({ summary: await api.draftPost(t, brief, form.title.trim()) });
    } catch (e) {
      toast((e as Error).message);
    } finally {
      setDrafting(false);
    }
  };

  const post = async () => {
    setConfirm(false);
    setPosting(true);
    try {
      const path = photo ? await api.uploadMedia(b.id, photo.blob, photo.png) : undefined;
      if (!scheduleAt) {
        await api.createPost(form, path);
        invalidate('posts', 'profile', 'activity');
        toast('Posted. Google checks posts first — usually a few minutes.');
      } else {
        await api.schedulePost(form, scheduleAt, path);
        invalidate('scheduled', 'activity');
        toast('Scheduled. RevYne will post it at the time you picked.');
      }
      if (editing) await api.cancelScheduled(editing.id).catch(() => {}); // best effort: the new post already went through
      invalidate('scheduled');
      if (sugId) {
        // Best effort: the post already went through, so never fail it over this.
        await api.markSuggestionUsed(sugId).catch(() => {});
        invalidate('suggestion');
      }
      s.back();
    } catch (e) {
      toast((e as Error).message || 'Could not post right now. Please try again.');
      setPosting(false);
    }
  };

  return (
    <>
      <AppBar title="New Google post" maxWidth={680} />
      <div className="page pushed" style={{ maxWidth: 680 }}>
        <Gap h={8} />
        {editing && (
          <div className="muted" style={{ fontSize: 'var(--fs-body)', padding: '10px 14px', background: 'var(--violet50)', borderRadius: 12, marginBottom: 12 }}>
            You are changing a scheduled post. The old one is cancelled when you schedule this one.{editing.mediaPath ? ' Add its photo again if you want one.' : ''}
          </div>
        )}
        <div className="row" style={{ gap: 8 }}>
          {api.POST_TYPES.map((x) => <SelectChip key={x.api} label={x.label} selected={t === x.api} onClick={() => set({ type: x.api })} />)}
        </div>
        <div className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 6 }}>{HINT[t]}</div>
        {t !== 'STANDARD' && (
          <>
            <Gap h={16} />
            <Counted value={form.title} max={58} onChange={(v) => set({ title: v })} placeholder={t === 'OFFER' ? 'Offer title, e.g. Diwali offer' : 'Event title'} />
            <div className="row" style={{ gap: 8 }}>
              <label className="obtn" style={{ flex: 1, cursor: 'pointer', position: 'relative' }}>
                <Icon name="event" />From {pretty(form.startDate)}
                <input type="date" min={today} value={form.startDate} onChange={(e) => set({ startDate: e.target.value, endDate: form.endDate && form.endDate < e.target.value ? e.target.value : form.endDate })} style={{ position: 'absolute', inset: 0, opacity: 0, cursor: 'pointer' }} />
              </label>
              <label className="obtn" style={{ flex: 1, cursor: 'pointer', position: 'relative' }}>
                <Icon name="event" />To {pretty(form.endDate)}
                <input type="date" min={form.startDate || today} value={form.endDate} onChange={(e) => set({ endDate: e.target.value })} style={{ position: 'absolute', inset: 0, opacity: 0, cursor: 'pointer' }} />
              </label>
            </div>
          </>
        )}
        <Gap h={24} />
        <SectionHeader title="Write it with AI" />
        <Gap h={8} />
        <Counted value={brief} max={600} rows={2} onChange={setBrief} placeholder="In a line: e.g. new designs of safety grills are ready" />
        <button className="tbtn" onClick={draft} disabled={drafting} style={{ marginLeft: -12 }}>
          {drafting ? <span className="spinner" style={{ width: 16, height: 16, borderWidth: 2 }} /> : <Icon name="auto_awesome" fill />}
          {form.summary ? 'Rewrite with AI' : 'Write with AI'}
        </button>
        <Gap h={8} />
        <SectionHeader title="Post text" />
        <Gap h={8} />
        <Counted value={form.summary} max={1500} rows={5} onChange={(v) => set({ summary: v })} placeholder="What customers will read. No phone numbers or links — use a button." />
        <Gap h={16} />
        <SectionHeader title="Photo" />
        <Gap h={8} />
        <input
          ref={file}
          type="file"
          accept="image/jpeg,image/png"
          hidden
          onChange={async (e) => {
            const f = e.target.files?.[0];
            e.target.value = '';
            if (f) setPhoto(await api.shrinkImage(f, 2048).catch(() => null));
          }}
        />
        {sug?.imageHint && (
          <div className="row" style={{ gap: 8, marginBottom: 10, alignItems: 'flex-start' }}>
            <Icon name="photo_camera" size={18} color="var(--violet)" />
            <span style={{ fontSize: 'var(--fs-body)', fontWeight: 600 }}>Photo idea: {sug.imageHint}</span>
          </div>
        )}
        {!photo ? (
          <>
            <button className="obtn" onClick={() => file.current?.click()}><Icon name="add_photo_alternate" />Add a photo (recommended)</button>
            {/* Poster studio: returns a PNG into the same `photo` state; nothing is posted until the owner confirms below. */}
            <button className="tbtn" onClick={() => setStudio(true)} style={{ marginTop: 6 }}><Icon name="auto_awesome" />Make an image</button>
          </>
        ) : (
          <div style={{ position: 'relative' }}>
            <img src={photo.url} alt="" style={{ width: '100%', height: 200, objectFit: 'cover', borderRadius: 16, display: 'block' }} />
            <button onClick={() => setPhoto(null)} className="ibtn" title="Remove photo" style={{ position: 'absolute', top: 8, right: 8, background: 'rgba(0,0,0,.54)', color: '#fff' }}><Icon name="close" /></button>
          </div>
        )}
        <Gap h={24} />
        {t === 'OFFER' ? (
          <>
            <SectionHeader title="Offer details (optional)" />
            <Gap h={8} />
            <Counted value={form.couponCode} max={58} onChange={(v) => set({ couponCode: v })} placeholder="Coupon code" />
            <Counted value={form.terms} max={500} rows={3} onChange={(v) => set({ terms: v })} placeholder="Terms and conditions" />
          </>
        ) : (
          <>
            <SectionHeader title="Button" />
            <Gap h={8} />
            <div className="row" style={{ gap: 8, flexWrap: 'wrap' }}>
              {api.POST_BUTTONS.map((x) => <SelectChip key={x.api} label={x.label} selected={form.button === x.api} onClick={() => set({ button: x.api })} />)}
            </div>
            {needsLink && (
              <>
                <Gap h={8} />
                <div className="field">
                  <span className="lead"><Icon name="link" /></span>
                  <input className="input has-icon" inputMode="url" value={form.buttonUrl} onChange={(e) => set({ buttonUrl: e.target.value })} placeholder="Link, e.g. instagram.com/yourshop" />
                </div>
              </>
            )}
          </>
        )}
        <Gap h={24} />
        <SectionHeader title="When" />
        <Gap h={8} />
        <div className="row" style={{ gap: 8, flexWrap: 'wrap' }}>
          <SelectChip label="Post now" selected={!scheduleAt} onClick={() => setScheduleAt(null)} />
          <SelectChip label={scheduleAt ? whenLabel(scheduleAt) : 'Schedule'} selected={!!scheduleAt} onClick={() => { if (!scheduleAt) setScheduleAt(nextSlotTime(slot, new Date()) ?? new Date(Date.now() + 3600e3)); setPicking(true); }} />
        </div>
        {picking && (
          <div className="row" style={{ gap: 8, marginTop: 12 }}>
            <input
              type="datetime-local"
              className="input"
              style={{ maxWidth: 280 }}
              min={localInput(new Date(Date.now() + 10 * 60e3))}
              max={localInput(new Date(Date.now() + 90 * 864e5))}
              defaultValue={localInput(scheduleAt ?? nextSlotTime(slot, new Date()) ?? new Date(Date.now() + 3600e3))}
              onChange={(e) => {
                if (!e.target.value) return;
                const at = new Date(e.target.value);
                if (at.getTime() < Date.now() + 10 * 60e3) return toast('Pick a time at least 10 minutes from now.');
                setScheduleAt(at);
              }}
            />
            <button className="tbtn" onClick={() => setPicking(false)}>Done</button>
          </div>
        )}
        <div className="sticky-actions on-page">
          <GradientButton
            label={scheduleAt ? 'Schedule post' : 'Post on Google'}
            icon={scheduleAt ? 'schedule_send' : 'send'}
            busy={posting}
            onClick={() => (form.summary.trim() ? setConfirm(true) : toast('Write the post text, or use AI to draft it.'))}
          />
        </div>
      </div>
      {studio && <PosterStudio onClose={() => setStudio(false)} onUse={(img) => { setPhoto(img); setStudio(false); }} />}
      {confirm && (
        <ConfirmDialog
          title={scheduleAt ? 'Schedule this post?' : 'Post this on Google?'}
          body={
            scheduleAt
              ? `RevYne will post it on your Google profile on ${whenLabel(scheduleAt)} (within 5 minutes of that time). You can cancel it until then.`
              : 'It appears on your Google profile in Search and Maps. Google checks posts first — usually a few minutes.'
          }
          action={scheduleAt ? 'Schedule' : 'Post'}
          onCancel={() => setConfirm(false)}
          onConfirm={post}
        />
      )}
    </>
  );
}
