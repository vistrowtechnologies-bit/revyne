// lib/features/google_profile/profile_editors.dart — each edit is confirmed, then sent to Google.
import { useState, type ReactNode } from 'react';
import { invalidate } from '../lib/query';
import { Switch } from 'react-aria-components';
import * as api from '../lib/api';
import { fullDateWeekday, timeLabel, weekdayName } from '../lib/format';
import { t, useLang } from '../i18n';
import { Card, ConfirmDialog, Gap, GradientButton, Icon, SelectChip, Sheet, useToast } from '../ui';

const WEEK = ['MONDAY', 'TUESDAY', 'WEDNESDAY', 'THURSDAY', 'FRIDAY', 'SATURDAY', 'SUNDAY'];
const DAY_INDEX: Record<string, number> = { SUNDAY: 0, MONDAY: 1, TUESDAY: 2, WEDNESDAY: 3, THURSDAY: 4, FRIDAY: 5, SATURDAY: 6 };
const weekLabel = (d: string) => weekdayName(DAY_INDEX[d], 'long');

export type EditorKind = 'description' | 'hours' | 'specialHours' | 'phone' | 'website';

function Frame({ title, subtitle, field, value, canSave = true, onClose, children }: { title: string; subtitle?: string; field: string; value: () => unknown; canSave?: boolean; onClose: () => void; children: ReactNode }) {
  useLang();
  const toast = useToast();
  const [saving, setSaving] = useState(false);
  const [confirm, setConfirm] = useState(false);
  const save = async () => {
    setConfirm(false);
    setSaving(true);
    try {
      await api.updateProfile(field, value());
      invalidate('profile', 'activity');
      toast(t('editor.toast.sent'));
      onClose();
    } catch (e) {
      toast((e as Error).message || t('editor.toast.failed'));
      setSaving(false);
    }
  };
  return (
    <Sheet label={title} onClose={() => !saving && onClose()}>
      <h2 className="h-small">{title}</h2>
      {subtitle && <div className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 4 }}>{subtitle}</div>}
      <Gap h={16} />
      {children}
      <Gap h={16} />
      <GradientButton label={t('editor.update')} icon="cloud_upload" busy={saving} disabled={!canSave} onClick={() => setConfirm(true)} />
      {confirm && (
        <ConfirmDialog
          title={t('editor.confirm.title')}
          body={t('editor.confirm.body')}
          action={t('editor.confirm.action')}
          onCancel={() => setConfirm(false)}
          onConfirm={save}
        />
      )}
    </Sheet>
  );
}

export function ProfileEditor({ kind, profile, onClose }: { kind: EditorKind; profile: api.GbpProfile; onClose: () => void }) {
  if (kind === 'description') return <DescriptionEditor current={profile.description} onClose={onClose} />;
  if (kind === 'hours') return <HoursEditor current={profile.hours} split={profile.splitHours} onClose={onClose} />;
  if (kind === 'specialHours') return <HolidayEditor current={profile.specialHours} onClose={onClose} />;
  return <TextEditor field={kind} current={kind === 'phone' ? profile.phone : profile.website} onClose={onClose} />;
}

function DescriptionEditor({ current, onClose }: { current: string; onClose: () => void }) {
  useLang();
  const toast = useToast();
  const [text, setText] = useState(current);
  const [drafting, setDrafting] = useState(false);
  return (
    <Frame title={t('editor.desc.title')} subtitle={t('editor.desc.sub')} field="description" value={() => text.trim()} canSave={text.trim() !== current.trim()} onClose={onClose}>
      <div style={{ textAlign: 'right' }}>
        <button
          className="tbtn"
          disabled={drafting}
          onClick={async () => {
            setDrafting(true);
            try {
              setText(await api.draftDescription());
            } catch (e) {
              toast((e as Error).message);
            } finally {
              setDrafting(false);
            }
          }}
        >
          {drafting ? <span className="spinner" style={{ width: 16, height: 16, borderWidth: 2 }} /> : <Icon name="auto_awesome" fill />}
          {text ? t('editor.desc.improve') : t('editor.desc.write')}
        </button>
      </div>
      <textarea className="input" rows={6} maxLength={750} value={text} onChange={(e) => setText(e.target.value)} placeholder={t('editor.desc.placeholder')} />
      <div className="counter">{text.length}/750</div>
    </Frame>
  );
}

function TextEditor({ field, current, onClose }: { field: 'phone' | 'website'; current: string; onClose: () => void }) {
  useLang();
  const phone = field === 'phone';
  const [text, setText] = useState(phone ? current.replace(/^\+91\s*/, '') : current);
  return (
    <Frame
      title={phone ? t('editor.phone.title') : t('google.contact.website')}
      subtitle={phone ? t('editor.phone.sub') : t('editor.website.sub')}
      field={field}
      value={() => text.trim()}
      canSave={!phone || !!text.trim()}
      onClose={onClose}
    >
      <div className="field">
        <span className="lead"><Icon name={phone ? 'call' : 'language'} />{phone && <b>+91</b>}</span>
        <input autoFocus className="input" style={{ paddingLeft: phone ? 92 : 48 }} inputMode={phone ? 'tel' : 'url'} value={text} onChange={(e) => setText(e.target.value)} placeholder={phone ? '98765 43210' : 'yourshop.in'} />
      </div>
    </Frame>
  );
}

function HoursEditor({ current, split, onClose }: { current: api.DayHours[]; split: boolean; onClose: () => void }) {
  useLang();
  const [days, setDays] = useState<Record<string, api.DayHours | null>>(() => Object.fromEntries(WEEK.map((d) => [d, current.find((h) => h.day === d) ?? null])));
  const set = (d: string, v: api.DayHours | null) => setDays((x) => ({ ...x, [d]: v }));
  const copyMonday = () => {
    const mon = days.MONDAY;
    setDays((x) => {
      const n = { ...x };
      for (const d of WEEK.slice(1)) if (d !== 'SUNDAY' || x.SUNDAY) n[d] = mon ? { day: d, open: mon.open, close: mon.close } : null;
      return n;
    });
  };
  return (
    <Frame
      title={t('google.hours.title')}
      subtitle={split ? t('editor.hours.subSplit') : t('editor.hours.sub')}
      field="hours"
      value={() => WEEK.filter((d) => days[d]).map((d) => days[d])}
      onClose={onClose}
    >
      {WEEK.map((d) => {
        const h = days[d];
        return (
          <div key={d} className="row" style={{ gap: 8, minHeight: 46 }}>
            <span style={{ width: 96, fontWeight: 700, fontSize: 'var(--fs-card-title)' }}>{weekLabel(d)}</span>
            <Switch className="switch-wrap" aria-label={t('editor.hours.openOn', { day: weekLabel(d) })} isSelected={!!h} onChange={(on) => set(d, on ? { day: d, open: '09:00', close: '18:00' } : null)}>
              {({ isSelected }) => <span className={`switch${isSelected ? ' on' : ''}`} />}
            </Switch>
            {!h ? (
              <span className="muted" style={{ fontWeight: 600, marginLeft: 4 }}>{t('hours.closed')}</span>
            ) : (
              <>
                <input type="time" className="time-input" value={h.open === '24:00' ? '00:00' : h.open} onChange={(e) => set(d, { ...h, open: e.target.value })} />
                <span>–</span>
                <input type="time" className="time-input" value={h.close === '24:00' ? '00:00' : h.close} onChange={(e) => set(d, { ...h, close: e.target.value })} />
              </>
            )}
          </div>
        );
      })}
      <button className="tbtn" style={{ marginLeft: -12 }} onClick={copyMonday}><Icon name="content_copy" />{t('editor.hours.copyMonday')}</button>
    </Frame>
  );
}

function HolidayEditor({ current, onClose }: { current: api.SpecialDay[]; onClose: () => void }) {
  useLang();
  const [days, setDays] = useState<api.SpecialDay[]>(() => [...current].sort((a, b) => a.date.localeCompare(b.date)));
  const [adding, setAdding] = useState('');
  const today = api.isoDate(new Date());
  const max = api.isoDate(new Date(Date.now() + 365 * 864e5));
  const pretty = (iso: string) => fullDateWeekday(new Date(`${iso}T00:00:00`));
  const upd = (i: number, v: api.SpecialDay) => setDays((x) => x.map((y, j) => (j === i ? v : y)));
  return (
    <Frame title={t('editor.holiday.title')} subtitle={t('editor.holiday.sub')} field="specialHours" value={() => days} onClose={onClose}>
      {days.length === 0 && <div className="muted" style={{ marginBottom: 8 }}>{t('editor.holiday.none')}</div>}
      <div className="col" style={{ gap: 8 }}>
        {days.map((d, i) => (
          <Card key={d.date} pad="10px 4px 12px 14px">
            <div className="row">
              <span className="grow" style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{pretty(d.date)}</span>
              <button className="ibtn" title={t('editor.holiday.remove')} onClick={() => setDays((x) => x.filter((_, j) => j !== i))}><Icon name="delete" color="var(--muted)" /></button>
            </div>
            <div className="row" style={{ gap: 8 }}>
              <SelectChip label={t('hours.closed')} selected={d.closed} onClick={() => upd(i, { date: d.date, closed: true })} />
              <SelectChip label={t('editor.holiday.open')} selected={!d.closed} onClick={() => upd(i, { date: d.date, closed: false, open: '10:00', close: '14:00' })} />
            </div>
            {!d.closed && (
              <div className="row" style={{ gap: 8, marginTop: 8 }}>
                <input type="time" className="time-input" value={d.open} onChange={(e) => upd(i, { ...d, open: e.target.value })} />
                <span>–</span>
                <input type="time" className="time-input" value={d.close} onChange={(e) => upd(i, { ...d, close: e.target.value })} />
                <span className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{timeLabel(d.open ?? '10:00')} – {timeLabel(d.close ?? '14:00')}</span>
              </div>
            )}
          </Card>
        ))}
      </div>
      <Gap h={8} />
      <label className="obtn" style={{ position: 'relative', cursor: 'pointer' }}>
        <Icon name="add" />{t('editor.holiday.addDate')}
        <input
          type="date"
          min={today}
          max={max}
          value={adding}
          onChange={(e) => {
            const v = e.target.value;
            setAdding('');
            if (v && !days.some((d) => d.date === v)) setDays((x) => [...x, { date: v, closed: true }].sort((a, b) => a.date.localeCompare(b.date)));
          }}
          style={{ position: 'absolute', inset: 0, opacity: 0, cursor: 'pointer' }}
        />
      </label>
    </Frame>
  );
}
