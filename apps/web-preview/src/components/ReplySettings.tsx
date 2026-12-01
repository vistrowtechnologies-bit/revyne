// Per-rating AI reply settings (build order step 3). Opened from Reviews. Changes only how
// AI drafts are written; the owner still edits and confirms every reply before it is posted.
import { useState } from 'react';
import { useBusiness } from '../store';
import { invalidate } from '../lib/query';
import { updateReplySettings } from '../lib/api';
import { GROUP_OPTIONS, LANGUAGE_OPTIONS, MORE_LANGUAGES, MORE_LANGUAGES_LIVE, SLIDER_STOPS, sampleReply, type ReplyGroup, type ReplyLength, type ReplySettings } from '../lib/replySettings';
import { FilterChips, SearchPicker } from './kit';
import { Gap, GradientButton, Icon, Sheet, useToast } from '../ui';
import { t, useLang } from '../i18n';

const BASE_LANGS = ['same', 'en', 'hi', 'hinglish'];

export default function ReplySettingsSheet({ onClose }: { onClose: () => void }) {
  useLang();
  const b = useBusiness();
  const toast = useToast();
  const [s, setS] = useState<ReplySettings>(b.replySettings);
  const [group, setGroup] = useState<ReplyGroup>('high');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [more, setMore] = useState(false);
  const cur = s[group];
  const extra = MORE_LANGUAGES.find((l) => l.value === cur.language);
  const tLang = (v: string, fallback: string) => (BASE_LANGS.includes(v) ? t(`replyset.lang.${v}`) : fallback);
  const langOptions = LANGUAGE_OPTIONS.map((l) => ({ ...l, label: tLang(l.value, l.label) }));
  const langLabel = extra?.label ?? langOptions.find((l) => l.value === cur.language)?.label ?? t('replyset.reviewLang');
  const languageChips = extra ? [...langOptions, { value: extra.value, label: extra.label }] : langOptions;
  const sample = sampleReply(group, cur, b.name, b.category);
  const set = (p: Partial<ReplySettings[ReplyGroup]>) => setS((x) => ({ ...x, [group]: { ...x[group], ...p } }));

  const save = async () => {
    setBusy(true);
    setError(null);
    try {
      await updateReplySettings(b.id, s);
      invalidate('business');
      toast(t('replyset.toast.saved'));
      onClose();
    } catch {
      setError(t('replyset.saveFailed'));
      setBusy(false);
    }
  };

  return (
    <Sheet label={t('replyset.title')} onClose={() => !busy && onClose()}>
      <h2 className="h-small">{t('replyset.title')}</h2>
      <div className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 4 }}>{t('replyset.intro')}</div>
      <Gap h={16} />
      <FilterChips label={t('replyset.group')} options={GROUP_OPTIONS.map((g) => ({ ...g, label: t(`replyset.group.${g.value}`) }))} value={group} onChange={setGroup} />
      <div className="muted" style={{ fontSize: 'var(--fs-chip)', marginTop: 8 }}>{t(`replyset.note.${group}`)}</div>
      <Gap h={16} />
      <div className="rs-label">{t('replyset.example')}</div>
      <div className="rs-sample" aria-live="polite">{sample ?? t('replyset.noExample', { lang: langLabel })}</div>
      {sample && <div className="muted" style={{ fontSize: 'var(--fs-chip)', marginTop: 4 }}>
        {t('replyset.fixedExample', { cat: b.category ? t('replyset.fixedCat', { cat: b.category.toLowerCase() }) : '', lang: cur.language === 'same' ? t('replyset.fixedLang') : '' })}
      </div>}
      <Gap h={16} />
      <div className="rs-label">{t('replyset.length')}</div>
      <LengthControl value={cur.length} onChange={(length) => set({ length })} />
      <Gap h={16} />
      <div className="rs-label">{t('replyset.language')}</div>
      <FilterChips label={t('replyset.language')} options={languageChips} value={cur.language} onChange={(language) => set({ language })} />
      {MORE_LANGUAGES_LIVE && <button className="tbtn" style={{ marginTop: 6 }} onClick={() => setMore(true)}><Icon name="language" />{t('replyset.more')}</button>}
      {more && (
        <SearchPicker
          title={t('replyset.more')}
          searchLabel={t('replyset.searchLanguages')}
          options={MORE_LANGUAGES.map((l) => ({ value: l.value, label: l.label, hint: l.native }))}
          value={cur.language}
          onPick={(v) => { set({ language: v as ReplySettings[ReplyGroup]['language'] }); setMore(false); }}
          onClose={() => setMore(false)}
        />
      )}
      <Gap h={20} />
      {error && <div role="alert" style={{ color: 'var(--danger)', fontSize: 'var(--fs-body)', marginBottom: 8 }}>{error}</div>}
      <div className="sticky-actions">
        <GradientButton label={t('replyset.save')} icon="check" busy={busy} onClick={save} />
        <div style={{ textAlign: 'center', marginTop: 8 }}>
          <button className="tbtn" onClick={onClose} disabled={busy}>{t('common.cancel')}</button>
        </div>
      </div>
    </Sheet>
  );
}

/** Length: a switch for Automatic, then a four-stop slider (Ultra short, Short, Medium, Long). */
function LengthControl({ value, onChange }: { value: ReplyLength; onChange: (v: ReplyLength) => void }) {
  const auto = value === 'auto';
  const idx = Math.max(0, SLIDER_STOPS.findIndex((x) => x.value === value));
  return (
    <div>
      <FilterChips
        label={t('replyset.lengthMode')}
        options={[{ value: 'auto', label: t('replyset.auto') }, { value: 'manual', label: t('replyset.choose') }]}
        value={auto ? 'auto' : 'manual'}
        onChange={(m) => onChange(m === 'auto' ? 'auto' : auto ? 'short' : value)}
      />
      <input
        type="range"
        className="rs-slider"
        min={0}
        max={SLIDER_STOPS.length - 1}
        step={1}
        value={idx}
        disabled={auto}
        aria-label={t('replyset.length')}
        aria-valuetext={t(`replyset.stop.${SLIDER_STOPS[idx].value}`)}
        onChange={(e) => onChange(SLIDER_STOPS[Number(e.target.value)].value)}
      />
      <div className="rs-ticks" aria-hidden>
        {SLIDER_STOPS.map((x, i) => <span key={x.value} className={!auto && i === idx ? 'on' : ''}>{t(`replyset.stop.${x.value}`)}</span>)}
      </div>
    </div>
  );
}
